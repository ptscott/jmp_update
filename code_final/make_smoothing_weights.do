* calculate distances based on lat/lot
* then make smoothing weights based on these distances

sort fips
gen countyindex = _n
save st_temp, replace

gen ones = 1
drop fips
reshape wide lat lon, i(ones) j(countyindex)
save temp_transpose, replace

use st_temp, clear
gen ones = 1
merge m:1 ones using temp_transpose
drop _merge

su countyindex
local zmax = r(max)
forvalues z=1/`zmax' {
	gen dlon = (lon`z' - lon)
	gen dlat = (lat`z' - lat)
	gen a = (sin(dlat/2*_pi/180))^2 + cos(lat*_pi/180) * cos(lat`z'*_pi/180) * (sin(dlon*_pi/180/2))^2 
	gen d`z' = 6373 * 2 * atan2( sqrt(a), sqrt(1-a) ) 
	drop dlon dlat a
}
drop lat* lon*

* weights between counties
forvalues z=1/`zmax' {
	gen w`z' = 1/(1+d`z'/2)^2
*	replace w`z' = 0 if d`z' >= 160
}

* total weights by county
forvalues z=1/`zmax' {
	egen tw`z' = total(w`z')
} 

* normalize weights
forvalues z=1/`zmax' {
	replace w`z' = w`z'/tw`z'
} 

* transpose so that target county is in a row, comparison counties are columns
keep  fips countyindex w*
reshape long w, i(fips) j(compindex)
rename countyindex z
rename compindex countyindex
drop fips
reshape wide w, i(countyindex) j(z)

* put fips codes back in
merge 1:1 countyindex using st_temp
drop _merge
order fips countyindex lat lon

