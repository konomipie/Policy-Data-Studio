# Investigating Road Deaths in Singapore & Looking Closely at Vision Zero (NYC, Sweden)
This project first looks at the road safety landscape in Singapore. Then, I look at Vision Zero, a prominent road safety strategy implemented in New York City and Sweden, to see if it could be adopted in Singapore.

The final data story is available here [Link](https://jovantay.substack.com/p/getting-below-two).

# Project Overview
My analysis focuses on 
- Road death trends in Singapore
- Road death rates standardized for population
- Research based on publications and official releases.

# Required Libraries
This project uses
- library(tidyverse)
- library(janitor)
- library(readxl)
- library(ggplot2)
- library(lubridate)
- library(tidycensus)* (Use your own CENSUS API Key)

```
## Sets API key
census_api_key(YOURKEY, overwrite = FALSE, install = FALSE)
```

# Folder Structure
The files are organized into the following:
#### 0- raw data
Contains original, unmodified files downloaded from the sources.
#### 1- processed data
Contains renamed versions of the raw data files. The contents are unchanged.
The folder also contains data dictionaries, and a metadata file that documents when and where the files were obtained.
#### 2- code
Contains the primary script (main.R) used to import, analyze, and visualize.

There is another script validating the data for road deaths in New York City.
**In these data files, the check surfaced discrepancies between the individual user-type death category (motorist, cyclist, or pedestrian) and the total deaths.**
The final amounts may differ from official city statistics. 
#### 3- output
Contains all figures and other outputs generated directly by the code. 
A sub-folder here contains all final edited figures used in the final data story.

# Notes on Data
## Inconsistent Definition for Swedish Road Deaths 
There were classification changes throughout the whole period the data was available for. I focused on the period 2010 onwards for comparability.
1. From 1960 to 1993, actual road traffic accidents (Dödade i regelrätta olyckor). 
2. From 1994 to 2002, adds accidents, illnesses, and suicides (Olyckor + sjukdom + självmord). In this period, data managers could not determine how the earlier deaths caused by illness or suicide had been classified. 
3. From 2003 to 2009,  took out illness-related deaths, leaving accidents + suicides (Olyckor + självmord). 
4. From 2010, the statistic reverted to the first use to actual road traffic accidents.

## Missing 2020 American Community Survey 1-Yr Estimate for NYC Population
This was native to the data source. I have opted to omit this data point and interpretation as it is non-meaningful due to COVID-19 impact.

## 2025 NYC Population Estimate
Since the ACS 1-Yr estimate for 2025 has not been released yet (September 2026), I used the Census Bureau Vintage 2025 population estimate as the set is sparse. It is not perfectly comparable.

Source: [U.S. Census Bureau Vintage Population Estimates 2025](https://www.census.gov/newsroom/press-releases/2026/vintage-2025-city-town-pop-estimates.html)
