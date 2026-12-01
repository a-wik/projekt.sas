/* B3 - osoba 5, pkt 5. Uruchom jako caly program w SAS Workbench. */
%let path=/workspaces/myfolder/B3;
%include "&path/05_common.sas";

ods pdf file="&path/05_wyniki_diagnostyka.pdf";
ods graphics on;

/* 1. Odtworzenie MAR, m=30, bez zmiany plikow osoby 4. */
%impute05(m=30,iter=20,out=work.imp30);
%audit05(data=work.imp30,m=30);
title 'B3: kontrola poprawnosci 30 imputacji';
proc print data=work.audit05 noobs; run;
%fit05(data=work.imp30,m=30,out=work.base05);
data proj.mi_diagnostics;
    set work.base05;
run;

title 'B3: FMI, RIV i RE dla kontrastu A vs B';
proc print data=work.base05 noobs;
    var M BetVar WinVar TotVar RIVar FracMiss RelEff MCSE;
run;

/* Porownanie z wynikami przekazanymi przez osobe 4, jesli dostepne. */
%macro reference05;
    %if %sysfunc(exist(proj.mi_summary)) and %sysfunc(exist(proj.mi_varinfo)) %then %do;
        data work.compare05;
            merge work.base05(keep=Beta SE FracMiss rename=(Beta=Beta_new SE=SE_new FracMiss=FMI_new))
                  proj.mi_summary(keep=Beta SE rename=(Beta=Beta_ref SE=SE_ref))
                  proj.mi_varinfo(where=(lowcase(Parm)='contact' and strip(contact)='1')
                                 keep=Parm contact FracMiss rename=(FracMiss=FMI_ref));
            Diff_Beta=Beta_new-Beta_ref;
            Diff_SE=SE_new-SE_ref;
            Diff_FMI=FMI_new-FMI_ref;
            if max(abs(Diff_Beta),abs(Diff_SE),abs(Diff_FMI))>0.0001 then
                put 'WARNING: B3-05: Odtworzenie MAR rozni sie od wynikow osoby 4.';
            format Beta_new Beta_ref SE_new SE_ref FMI_new FMI_ref Diff_Beta Diff_SE Diff_FMI 12.6;
        run;
        title 'B3: zgodnosc odtworzonego MAR z wynikami osoby 4';
        proc print data=work.compare05 noobs; run;
    %end;
%mend;
%reference05;

/* 2. Rozklady obserwowane i imputowane. Obserwowane liczone raz;
      imputowane najpierw osobno w kazdej imputacji. */
proc sql;
    create table work.obs05 as
    select contact, 'Observed' as Source length=12, count(*) as N,
           mean(y_newdeposit) as Rate, . as SD, . as MinRate, . as MaxRate
    from work.b3_05 where R_Y=0 group by contact;
    create table work.rates05 as
    select _Imputation_, contact, count(*) as N, mean(y_newdeposit) as Rate
    from work.imp30 where R_Y=1 group by _Imputation_, contact;
    create table work.imp_rates05 as
    select contact, 'Imputed' as Source length=12, mean(N) as N,
           mean(Rate) as Rate, std(Rate) as SD, min(Rate) as MinRate, max(Rate) as MaxRate
    from work.rates05 group by contact;
quit;
data proj.mi_rates;
    set work.obs05 work.imp_rates05;
    format Rate SD MinRate MaxRate percent9.2;
run;
title 'B3: odsetek Y=1 wsrod obserwowanych i imputowanych';
proc print data=proj.mi_rates noobs; run;
proc sgplot data=proj.mi_rates;
    vbar contact / response=Rate stat=mean group=Source groupdisplay=cluster datalabel;
    yaxis label='Odsetek Y=1' grid min=0;
    xaxis label='CONTACT (1=A, 2=B)';
    keylegend / title='Zrodlo';
run;

/* 3. Zmiennosc m zakonczonych imputacji - NIE jest to slad iteracji FCS. */
title 'B3: odsetek Y=1 wsrod imputowanych w kolejnych zbiorach';
proc sgplot data=work.rates05;
    series x=_Imputation_ y=Rate / group=contact markers;
    xaxis label='Numer zakonczonej imputacji' integer;
    yaxis label='Odsetek Y=1 wsrod imputowanych' grid;
    format Rate percent8.1;
run;

/* 4. Stabilnosc wzgledem m: jeden przebieg m=100, podzbiory pierwszych m.
      Dodatkowy punkt m=30 z niezaleznego odtworzenia uzytego w raporcie. */
%impute05(m=100,iter=20,out=work.imp100);
%audit05(data=work.imp100,m=100);
%macro stability05;
    %local i m;
    %do i=1 %to 6;
        %let m=%scan(5 10 20 30 50 100,&i);
        data work.sub05;
            set work.imp100;
            where _Imputation_<=&m;
        run;
        %fit05(data=work.sub05,m=&m,out=work.stab&i);
    %end;
%mend;
%stability05;
data proj.mi_stability;
    set work.stab1-work.stab6;
run;
title 'B3: stabilnosc kontrastu wzgledem liczby imputacji';
proc print data=proj.mi_stability noobs;
    var M Beta SE P_value OR Lower_CI Upper_CI FracMiss RIVar RelEff MCSE;
run;
proc sgplot data=proj.mi_stability;
    band x=M lower=Lower_CI upper=Upper_CI / transparency=0.65;
    series x=M y=OR / markers;
    refline 1 / axis=y lineattrs=(pattern=shortdash);
    xaxis label='Liczba imputacji' values=(5 10 20 30 50 100);
    yaxis label='OR A/B i 95% PU' grid;
run;
proc sgplot data=proj.mi_stability;
    series x=M y=FracMiss / markers;
    xaxis label='Liczba imputacji' values=(5 10 20 30 50 100);
    yaxis label='FMI' grid min=0;
run;

/* 5. Stabilnosc wzgledem NBIter, nie formalny test zbieznosci.
      Tylko Y ma braki, wiec brak sprzezenia miedzy imputowanymi cechami. */
%impute05(m=30,iter=5,out=work.imp5iter);
%audit05(data=work.imp5iter,m=30);
%fit05(data=work.imp5iter,m=30,out=work.iter5);
%impute05(m=30,iter=50,out=work.imp50iter);
%audit05(data=work.imp50iter,m=30);
%fit05(data=work.imp50iter,m=30,out=work.iter50);
data proj.mi_iter_stability;
    set work.iter5(in=a) work.base05(in=b) work.iter50(in=c);
    if a then NBIter=5;
    if b then NBIter=20;
    if c then NBIter=50;
run;
title 'B3: wrazliwosc wynikow na liczbe iteracji FCS (m=30)';
proc print data=proj.mi_iter_stability noobs;
    var NBIter M Beta SE OR Lower_CI Upper_CI FracMiss RelEff MCSE;
run;
title;
ods pdf close;
