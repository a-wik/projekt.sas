/* B3 - uzupelniajaca analiza struktury danych (pkt 1). */
/* Przy samodzielnym uruchomieniu domyslny folder B3.
   00_run_all.sas przekazuje jedna sciezke do wszystkich modulow. */
%if not %symexist(path) %then %do;
    %let path=/workspaces/myfolder/B3;
%end;
%include "&path/00_setup.sas";

options orientation=portrait;
ods pdf file="&path/01_wyniki_struktura.pdf";
ods graphics on;
title 'B3: struktura danych';
proc contents data=proj.dane; run;
title 'B3: statystyki opisowe AGE';
proc means data=proj.dane n nmiss mean std min p25 median p75 max maxdec=2;
    var age;
run;
proc univariate data=proj.dane;
    var age;
run;
title 'B3: histogram wieku';
proc sgplot data=proj.dane;
    histogram age / binwidth=5;
    xaxis label='Wiek (lata)';
run;
title 'B3: wykres pudelkowy wieku';
proc sgplot data=proj.dane;
    vbox age;
    yaxis label='Wiek (lata)';
run;
title 'B3: rozklady cech skokowych';
proc freq data=proj.dane;
    tables contact education house_loan poutcome y_newdeposit / missing;
run;
%macro bars01;
    %local i v;
    %do i=1 %to 4;
        %let v=%scan(contact education house_loan poutcome,&i);
        title "B3: rozklad &v";
        proc sgplot data=proj.dane;
            vbar &v / stat=freq datalabel;
            yaxis label='Liczebnosc' grid;
        run;
    %end;
%mend;
%bars01;
/* Surowe odsetki tylko wsrod znanych odpowiedzi; brak nie oznacza Y=0. */
proc sql;
    create table proj.contact_rates01 as
    select contact, count(*) as N,
           sum(R_Y) as N_missing,
           sum(1-R_Y) as N_observed,
           sum(case when y_newdeposit=1 then 1 else 0 end) as N_success,
           mean(y_newdeposit) as Rate format=percent9.2,
           mean(R_Y) as MissingRate format=percent9.2
    from proj.dane group by contact order by contact;
quit;
title 'B3: odsetek Y=1 wsrod obserwowanych oraz odsetek brakow wg CONTACT';
proc print data=proj.contact_rates01 noobs; run;
proc sgplot data=proj.contact_rates01;
    vbar contact / response=Rate stat=mean datalabel;
    xaxis label='CONTACT (1=A, 2=B)';
    yaxis label='Odsetek Y=1 wsrod znanych odpowiedzi' min=0 grid;
run;
proc sgplot data=proj.contact_rates01;
    vbar contact / response=MissingRate stat=mean datalabel;
    yaxis label='Odsetek brakujacych Y' min=0 grid;
run;
title 'B3: liczebnosci brakow';
proc means data=proj.dane n nmiss;
    var age y_newdeposit;
run;
proc freq data=proj.dane;
    tables R_Y / missing;
run;
/* CLASS/FCS uwzglednia zmienne kategoryczne, NIMPUTE=0 nie imputuje. */
title 'B3: wzorce brakow danych (bez imputacji)';
proc mi data=proj.dane nimpute=0 seed=&seed;
    class y_newdeposit contact house_loan poutcome education;
    fcs logistic(y_newdeposit = contact age house_loan poutcome education);
    var contact age house_loan poutcome education y_newdeposit;
run;
title;
ods pdf close;
