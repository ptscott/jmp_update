


gen cropindex = 11 if regexm(dataitem,"corn, grain") 
replace cropindex = 12 if regexm(dataitem,"sorghum")
replace cropindex = 21 if regexm(dataitem,"soybeans")
replace cropindex = 31 if regexm(dataitem,"wheat, winter -")
replace cropindex = 32 if regexm(dataitem,"wheat, spring, durum")
replace cropindex = 33 if regexm(dataitem,"(excl durum)")
replace cropindex = 34 if regexm(dataitem,"barley -")
replace cropindex = 35 if regexm(dataitem,"oats")
replace cropindex = 41 if regexm(dataitem,"rice -")
replace cropindex = 51 if regexm(dataitem,"cotton") & regexm(dataitem,"upland") 
replace cropindex = 52 if regexm(dataitem,"cotton") & regexm(dataitem,"pima") 


gen crop = floor(cropindex/10)
gen subcrop = mod(cropindex,10)
