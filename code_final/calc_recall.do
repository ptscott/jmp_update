

    * note that rows are classifications, columns are true/validation data
    * note that we want recall rate for being classified within group of crops
    * that are included in the NASS data 

    replace A="name" if _n==1
    replace B="0" if _n==1

    * variable names from first row
    foreach var of varlist * {
        rename `var' v`=`var'[1]'
    }
    rename vname name

    drop if v0=="" & _n!=1
    drop if v0=="Kappa"
    drop if v0=="Omission"
    drop if v0=="Producer"
    replace v0="999" if v0=="Total"

    destring v0, replace

    rename v0 cdlid
    merge 1:1 cdlid using "${LUC_ROOT}cdl_codes.dta"
    replace j=0 if _merge==1
    replace nass=0 if _merge==1
    drop _merge

    drop vTotal vUser vCommission vKappa
    reshape long v, i(cdlid name) j(true)
    rename v count

    * note we want to separate crops that are in the NASS data vs others
    rename j crop_class
    rename nass nass_class
    rename cdlid cdlid_class
    gen nonnass_class = crop_class-nass_class

    drop if cdlid_class==999
    drop if cdlid_class==0

    * drop things classified as developed or water
    drop if cdlid_class == 111
    drop if cdlid_class == 112
    drop if cdlid_class >= 121 & cdlid_class <=124



    rename true cdlid
    merge m:1 cdlid using "${LUC_ROOT}cdl_codes.dta", keep(match)
    rename cdlid cdlid_true
    rename j crop_true
    rename nass nass_true
    gen nonnass_true = crop_true-nass_true


    * true crop (nass or not)
    gen ttruecrop = crop_true*count
    gen ttruenass = nass_true*count
    gen ttruenon  = nonnass_true*count


    * truly classified as crop
    gen tcorrectcrop = crop_class*crop_true*count
    gen tcorrectnass = nass_class*nass_true*count
    gen tcorrectnon  = nonnass_class*nonnass_true*count

    * classifying non-nass as nass crop and vice versa
    gen tnass_as_non  = nonnass_class*nass_true*count
    gen tnon_as_nass  = nass_class*nonnass_true*count



    collapse (sum) ttruecrop ttruenass ttruenon tcorrectcrop tcorrectnass tcorrectnon tnass_as_non tnon_as_nass

    gen recall_crop = tcorrectcrop/ttruecrop
    gen recall2 = tcorrectnass/ttruenass
    gen recall1  = tcorrectnon/ttruenon

    gen p2to1 = tnass_as_non/ttruenass
    gen p1to2 = tnon_as_nass/ttruenon
