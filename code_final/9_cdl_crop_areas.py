# python script to get CDL codes by year
# note that the NASS data we're going to compare to has the following crops:
#          BARLEY |     51,884        8.84        8.84
#            BEANS |      6,429        1.09        9.93
#           CANOLA |        986        0.17       10.10
#        CHICKPEAS |        271        0.05       10.14
#             CORN |    122,396       20.84       30.99
#           COTTON |     33,138        5.64       36.63
#         FLAXSEED |      8,322        1.42       38.05
#          LENTILS |        331        0.06       38.10
#          MUSTARD |         48        0.01       38.11
#             OATS |     64,740       11.02       49.14
#          PEANUTS |      4,675        0.80       49.93
#             PEAS |      2,161        0.37       50.30
#          PEPPERS |         12        0.00       50.30
#         POTATOES |     10,479        1.78       52.09
#             RICE |      5,667        0.97       53.05
#              RYE |     13,111        2.23       55.28
#        SAFFLOWER |        103        0.02       55.30
#          SORGHUM |     45,195        7.70       63.00
#         SOYBEANS |     85,962       14.64       77.64
#       SUGARBEETS |      7,161        1.22       78.85
#        SUNFLOWER |      6,168        1.05       79.91
#       SWEET CORN |      1,986        0.34       80.24
#   SWEET POTATOES |        986        0.17       80.41
#         TOMATOES |        349        0.06       80.47
#            WHEAT |    114,685       19.53      100.00

import os
import re
from pathlib import Path

from paths import CDL_END_YEAR, CDL_FULL_COVERAGE_START_YEAR, PROCESSED_DIR, RAW_DIR

# Regular expression pattern
pattern = re.compile(r'^\s*\d+\s+\w+$')

def convert_spaces_and_tabs(input_string):
    # Using regular expression (regex) to match one or more spaces or tabs
    multi_space_pattern = re.compile(r'\s+')
    
    # Replace matched pattern with a single tab
    output_string = multi_space_pattern.sub('\t', input_string)

    # also remove spaces from beginning
    output_string = output_string.lstrip(" \t")

    return output_string

def process_html_file(html_file,output_file):
    # Ensure HTML file exists
    if not os.path.isfile(html_file):
        print(f"File {html_file} does not exist.")
        return
    
    with open(html_file, 'r') as file, open(output_path, 'w') as output_file:
        # Loop over lines in the file
        for line in file:
            # output line if it matches the number + word pattern
            clean_line = line.replace('&quot;', '')
            if pattern.match(clean_line):
                output_file.write(convert_spaces_and_tabs(clean_line) + '\n')


for year in range(CDL_FULL_COVERAGE_START_YEAR, CDL_END_YEAR + 1): 
    # File Path
    candidates = [
        RAW_DIR / 'cropscape' / f'Metadata_Cropland-Data-Layer{year}.htm',
        RAW_DIR / 'cropscape' / f'Metadata_Cropland-Data-Layer-{year}.htm',
        RAW_DIR / 'cropscape' / str(year) / f'Metadata_Cropland-Data-Layer{year}.htm',
        RAW_DIR / 'cropscape' / str(year) / f'Metadata_Cropland-Data-Layer-{year}.htm',
    ]
    html_file = next((p for p in candidates if p.exists()), candidates[0])
    # Output File
    output_path = PROCESSED_DIR / ('codes' + str(year) + '.txt')
    process_html_file(html_file,output_path)

