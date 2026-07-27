library(tidyverse)
library(janitor)
library(readxl)
library(tidycensus)
library(lubridate)

# === Definitions ====
# Vision Zero implementation dates
nyc_policystart <- ymd("2014-01-01")
sweden_policystart <- ymd("1997-01-01")

# === Loading Data =====
# --- SIN Data ----
sgdf <- read_csv("1- processed data/SIN_TA.csv", 
                 col_types = cols(.default = col_character())) %>%
  filter(DataSeries == "Total Casualties Fatalities") %>%
  select(-DataSeries) %>%
  # original data stores the years as columns. need to reshape
  pivot_longer(everything(), names_to = "Year", values_to = "Fatalities") %>%
  mutate(year = as.numeric(Year),
         fatalities = as.numeric(Fatalities)) %>%
  select(year, fatalities) %>%
  mutate(year = ymd(paste0(year, "-01-01")))

glimpse(sgdf)

# --- SIN Homicide Deaths Data ----
sgdf2_mur <- read_csv("1- processed data/SIN_MUR.csv", 
                      col_types = cols(.default = col_character())) %>%
  dplyr::filter(DataSeries == "Total Victims Of Murder") %>%
  select(-DataSeries) %>%
  pivot_longer(everything(), names_to = "year", values_to = "fatalities")

sgdf2_mur

# --- NYC Data ----
nycdf <- read_csv( "1- processed data/NYC_TA.csv", show_col_types = FALSE ) %>% 
  select( COLLISION_ID, `CRASH DATE`, `NUMBER OF PERSONS KILLED`, `NUMBER OF MOTORIST KILLED`, 
          `NUMBER OF CYCLIST KILLED`, `NUMBER OF PEDESTRIANS KILLED` ) %>% 
  # remove without a official recorded id
  filter(!is.na(COLLISION_ID)) %>% 
  # make sure there is no repeats
  distinct(COLLISION_ID, .keep_all = TRUE) %>% 
  rename(total = `NUMBER OF PERSONS KILLED`, 
         motorist = `NUMBER OF MOTORIST KILLED`, 
         cyclist = `NUMBER OF CYCLIST KILLED`, 
         pedestrian = `NUMBER OF PEDESTRIANS KILLED` ) %>% 
  mutate(crash_date = as.POSIXct(`CRASH DATE`, format = "%m/%d/%Y"),
         manual_sum = motorist + cyclist + pedestrian,
         # Use the larger value when inconsistent. Keep NAs.
         fatalities = pmax(total, manual_sum, na.rm = TRUE)) %>%
  select(crash_date, fatalities) %>%
  group_by(year = year(crash_date)) %>%
  summarise(fatalities = sum(fatalities, na.rm = TRUE), .groups = "drop") %>%
  arrange(year) %>%
  mutate(year = ymd(paste0(year, "-01-01")))

glimpse(nycdf)

# --- SWE Data ----
swedf <- read_excel("1- processed data/SWE_TA.xlsx",sheet="0.0",
                 skip=6, na="ꓺ") %>% clean_names() %>%
  select(-7,-8) %>%
# original excel file had bilingual labels, relevant column label in English is in row 7.
# cleaned and dropped columns H and G as they are not relevant. Column G specify metadata within the readme.
  rename(accidents = killed_in_involuntary_accidents,
         illness = cases_of_illness, 
         suicides = suicides1,
         accidentnsuicide = killed_in_accidents_suicides,
         total = official_statistics) %>% 
  # clean col labels and class of variables
  mutate(
    across(c(accidents, illness, suicides, accidentnsuicide, total), as.numeric)) %>%
  mutate(year = ymd(paste0(year, "-01-01")))

glimpse(swedf)

# === Time Series Plot for Raw Counts ====
sg_p1_gen <- sgdf %>%
  filter(year >= as.Date("2000-01-01")) %>%
  ggplot(aes(x=year, y=fatalities)) +
  geom_line() + labs(
    title="Singapore's Recent Reversal in Fatalities \nRaises Questions About its Approach",
    y="Road Deaths",
    x=NULL,
    caption=paste("Sources: Singapore Department of Statistics,\n",
                  "Road Traffic Accident Casualties & Indicators on Population.")) +
  scale_y_continuous(limits=c(0,NA)) + 
  theme_minimal() + theme(plot.caption = element_text(size=6),
                          axis.title.y = element_text(size=9))
sg_p1_gen
ggsave("3- output/sg_plot1_fatal.png", dpi=300)



nyc_p1_gen <- ggplot(nycdf, aes(x=year, y=fatalities)) +
  geom_line() + labs(
    x=NULL,
    y="Road Deaths",
    caption=paste("Sources: NYC Open Data, Motor Vehicle Collisions (Crashes)")) +
  scale_y_continuous(limits=c(0,350)) + 
  geom_vline(xintercept = nyc_policystart,
             linetype = "dashed",
             color = "red",
             linewidth = 0.8) +                     
  annotate("text", x = nyc_policystart, y = Inf,
           label = "Vision Zero",
           vjust = 2, hjust = -0.05, color = "red")  +
  theme_minimal()
nyc_p1_gen 
ggsave("3- output/nyc_plot1_fatal.png", dpi=300)



swe_p1_gen <- ggplot(swedf, aes(x=year, y=total)) + 
  geom_line() + labs(
    x=NULL,
    y="Road Deaths",
    caption=paste("Sources: Swedish Transport Analysis, Road Traffic Injuries")) +
  scale_y_continuous(limits=c(0,NA)) + 
  geom_vline(xintercept = sweden_policystart,
             linetype = "dashed",
             color = "red",
             linewidth = 0.8) +                     
  annotate("text", x = sweden_policystart, y = Inf,
           label = "Vision Zero",
           vjust = 2, hjust = -0.05, color = "red")  +
  theme_minimal() 
swe_p1_gen
ggsave("3- output/swe_plot1_fatal.png", dpi=300)



# === Standardization to make fairer comparisons ====
# --- Singapore ----
          # taking population data
sg_pop <- read_csv("1- processed data/SIN_POP.csv", 
                   col_types = cols(.default = col_character())) %>%
  filter(DataSeries == "Total Population") %>%
  pivot_longer(everything(), names_to = "year", values_to = "pop") %>%
  filter(year != "DataSeries") %>%
  mutate(year = ymd(paste0(year, "-01-01")),
         pop = as.numeric(pop)) %>%
  arrange(year)

sgdf <- sgdf %>%
  left_join(sg_pop, by="year") %>%
  mutate(fatal_z = fatalities / pop * 100000)

# --- NYC ---- 
# remember to set your API Key!
# We are retrieving population estimates for NYC by ACS 1-Yr Survey
# Omit 2020 data because Census did not release them.
nyc_years <- setdiff(2012:2024, 2020)

# create a container to house estimates
nyc_pop <- tibble()
# Loop since 1-Y ACS estimates all live separately
for (x in nyc_years) {
  holding <- get_acs(
    geography = "place",
    state = "NY",
    # 1-Yr ACS
    variables = "B01003_001",
    year = x,
    survey = "acs1"
  ) %>%
    filter(NAME == "New York city, New York") %>% 
    mutate(
      year = ymd(paste0(x, "-01-01")),
      pop = estimate)
  
    nyc_pop <- bind_rows(nyc_pop, holding)
}
# 2025 ACS data is only available 2026 September. 
## nonetheless, I replace it with a Census Vintage Estimate
nyc_pop <- nyc_pop %>%
  select(year, pop) %>%
  add_row(
    year = ymd("2025-01-01"),
    pop = 8584629) %>% 
  arrange(year)

nycdf <- nycdf %>%
  left_join(nyc_pop, by = "year") %>%
  mutate(fatal_z = fatalities / pop * 100000)

# --- Sweden ---- 
swe_pop <- read_excel("1- processed data/SWE_POP.xlsx", 
                      # year is in row 5 and pop is in row 6.
                      skip=4, n_max = 2,
                      col_names = F) %>%
  # first column does not contain useful values
  select(-1) %>% 
  t() %>%
  as.data.frame() %>%
  set_names(c("year", "pop")) %>%
  mutate(
    year = ymd(paste0(year, "-01-01")),
    pop = as.numeric(pop))

swedf <- swedf %>%
  left_join(swe_pop, by = "year") %>%
  mutate(fatal_z = total / pop * 100000) # choice here to count total 
  
# === Population Standardized Time Series Plots ====
sg_p2_std <- sgdf %>% 
  filter(year >= as.Date("2010-01-01")) %>%
  ggplot(aes(x=year, y=fatal_z)) + geom_line() + 
  labs(
    x = NULL, 
    y = "Deaths per 100k residents",
    caption=paste("Sources: Singapore Department of Statistics,\n",
                  "Road Traffic Accident Casualties & Indicators on Population.")) + 
  scale_y_continuous(limits = c(0, 5)) + 
  theme_minimal() + theme(plot.caption = element_text(size=8),
                          plot.title = element_text(size = 15),
                          axis.title.y = element_text(size=12),
                          axis.text.x = element_text(size = 10),
                          axis.text.y = element_text(size = 10),
                          panel.grid.major = element_blank(),
                          panel.grid.minor = element_blank(),
                          axis.line = element_line(colour = "black", linewidth = 0.4))

sg_p2_std
ggsave("3- output/sg_plot2_fatalper100k.png", dpi=300)

nyc_p2_std <- nycdf %>%
  filter(year >= as.Date("2013-01-01")) %>%
  ggplot(aes(x = year, y = fatal_z)) +
  geom_line() +
  labs(
    x = NULL, 
    y = "Deaths per 100k residents",
    caption = paste("2020 Data is omitted as ACS 1-year estimates were not released.\n",
                    "Sources: NYC Open Data, Motor Vehicle Collisions (Crashes)\n",
                    "US Census Bureau, ACS 1-year estimates & 2025 Vintage estimates")) + 
  scale_y_continuous(limits = c(0, 5)) + 
  theme_minimal() + theme(plot.caption = element_text(size=8),
                        plot.title = element_text(size = 15),
                        axis.title.y = element_text(size=12),
                        axis.text.x = element_text(size = 10),
                        axis.text.y = element_text(size = 10),
                        panel.grid.major = element_blank(),
                        panel.grid.minor = element_blank(),
                        axis.line = element_line(colour = "black", linewidth = 0.4))

nyc_p2_std
ggsave("3- output/nyc_plot2_fatalper100k.png", dpi=300)

swe_p2_std <- swedf %>%
  filter(year >= as.Date("1995-01-01")) %>%
  ggplot(aes(x = year, y = fatal_z)) +
  geom_line() +
  labs(
    x = NULL, 
    y = "Deaths per 100k residents",
    caption=paste("Sources: Swedish Transport Analysis, Road Traffic Injuries;\n",
                  "Statistics Sweden, Population Statistics")) + 
  scale_y_continuous(limits = c(0, 7)) +
  theme_minimal() + theme(plot.caption = element_text(size=8),
                          plot.title = element_text(size = 15),
                          axis.title.y = element_text(size=12),
                          axis.text.x = element_text(size = 10),
                          axis.text.y = element_text(size = 10),
                          panel.grid.major = element_blank(),
                          panel.grid.minor = element_blank(),
                          axis.line = element_line(colour = "black", linewidth = 0.4))

swe_p2_std
ggsave("3- output/swe_plot2_fatalper100k.png", dpi=300)
