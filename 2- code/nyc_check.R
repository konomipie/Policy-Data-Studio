library(tidyverse)
library(lubridate)

# This script was first written when the totals did not match with the V0 Scorecard.
# I guessed that there was discrepancies between the sub-type and total.

nycdf_check <- read_csv(
  "1- processed data/NYC_TA.csv",
  show_col_types = FALSE) %>%
  select(COLLISION_ID, `CRASH DATE`, `NUMBER OF PERSONS KILLED`, `NUMBER OF MOTORIST KILLED`,
         `NUMBER OF CYCLIST KILLED`, `NUMBER OF PEDESTRIANS KILLED`) %>%
  filter(!is.na(COLLISION_ID)) %>%
  distinct(COLLISION_ID, .keep_all = TRUE) %>%
  rename(total = `NUMBER OF PERSONS KILLED`,
    motorist = `NUMBER OF MOTORIST KILLED`,
    cyclist = `NUMBER OF CYCLIST KILLED`,
    pedestrian = `NUMBER OF PEDESTRIANS KILLED`
  ) %>%
  mutate(manual_sum = motorist + cyclist + pedestrian,
         # I create a new boolean to check if total = motor + cyclist + pedestrian for each case
         match = total == manual_sum)

nycdf_check %>%
  summarise(
    collision_records = n(), # total records
    matching_records = sum(match %in% TRUE), # consistent records
    inconsistent_records = sum(match %in% FALSE), # added and original total does not add up
    incomplete_records = sum(is.na(match)) # missing data.
  )

nycdf_check %>%
  filter(is.na(match) | !match) %>%
  count(total, motorist, cyclist, pedestrian, manual_sum, sort = TRUE)

