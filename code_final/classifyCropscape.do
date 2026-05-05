* convert's cropscape's detailed classifications into my categories

forvalues yr=2006/${LUC_ANALYSIS_END_YEAR} {

* feed grains: corn, sorghum
capture gen j`yr' = 1 if z`yr'==1 | z`yr'==12 | z`yr'==13
capture replace j`yr' = 1 if z`yr'==4

* soybeans
capture replace j`yr' = 2 if z`yr'==5

* small grains: wheat, barley, oats, rye, millet
capture replace j`yr' = 3 if z`yr'>=21 & z`yr'<=29

* rice
capture replace j`yr' = 4 if z`yr'==3

* cotton
capture replace j`yr' = 5 if z`yr'==2

* other crops
capture replace j`yr' = 6 if j`yr' ==. & z`yr'<=35
capture replace j`yr' = 6 if j`yr' ==. & z`yr'>=38 & z`yr'<=57
capture replace j`yr' = 6 if j`yr' ==. & z`yr'>=66 & z`yr'<=80
capture replace j`yr' = 6 if z`yr'==182
capture replace j`yr' = 6 if z`yr'>=204

* other land
capture replace j`yr' = 7 if j`yr' ==. & z`yr'<=80
capture replace j`yr' = 7 if z`yr'>=141 & z`yr'<=143
capture replace j`yr' = 7 if z`yr'==87 | z`yr'==90 | z`yr'==131 | z`yr'==152 | z`yr'==171 | z`yr'==176 | z`yr'==181 | z`yr'==190 | z`yr'==195

* to be thrown own: developed land, water
capture replace j`yr' = 8 if  j`yr' ==. & z`yr'<=92
capture replace j`yr' = 8 if z`yr'>=121 & z`yr'<=124
capture replace j`yr' = 8 if z`yr'==111 | z`yr'==112

}
