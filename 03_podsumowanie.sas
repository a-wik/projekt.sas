/* B3 - osoba 3, pkt 4: porownanie MCAR, MAR i MNAR.
   Uruchom caly program po wykonaniu modulow 03, 04 i 05_mnar.
   Nie uruchamia imputacji, nie zmienia danych wejsciowych. */
%let path = /workspaces/myfolder/B3;
options obs=max nosyntaxcheck;
libname proj "&path";

%macro check_inputs;
    %local i ds;
    %do i=1 %to 3;
        %let ds=%scan(mcar_summary mi_summary mnar_summary,&i);
        %if not %sysfunc(exist(proj.&ds)) %then %do;
            %put ERROR: [B3-03] Brak zbioru proj.&ds.;
            %abort cancel;
        %end;
    %end;
%mend;
%check_inputs;

/* Nazwy Model i Conclusion definiujemy przed SET, aby uniknac obciecia. */
data work.comparison03;
    length Model $60 Scenario $8 Conclusion_PL $40;
    set proj.mcar_summary(in=a)
        proj.mi_summary(in=b)
        proj.mnar_summary(in=c where=(Delta ne 0));
    if a then do;
        Model='MCAR (complete cases)'; Scenario='MCAR'; SortKey=1;
    end;
    else if b then do;
        Model='MAR (MI FCS, m=30)'; Scenario='MAR'; SortKey=2;
    end;
    else if c then do;
        if Scenario='COMMON' then do;
            Model=catx(' ','MNAR COMMON',cats('delta=',strip(put(Delta,best12.))));
            SortKey=10+Delta;
        end;
        else if Scenario='DIFF' then do;
            Model=catx(' ','MNAR DIFF',cats('t=',strip(put(Delta,best12.))));
            SortKey=20+Delta;
        end;
    end;
    if nmiss(Beta,SE,P_value,OR,Lower_CI,Upper_CI)=0 then do;
        if Upper_CI<1 then Conclusion_PL='B - istotnie wyzsze szanse';
        else if Lower_CI>1 then Conclusion_PL='A - istotnie wyzsze szanse';
        else Conclusion_PL='Brak istotnej roznicy';
        OddsChangePct=100*(OR-1);
    end;
    Selected=(a or b or (Scenario='COMMON' and Delta in (-1,1))
                    or (Scenario='DIFF' and Delta in (1.5,2,3,4)));
    keep SortKey Selected Model Scenario Delta Delta_0 Delta_A Delta_B
         Beta SE P_value OR Lower_CI Upper_CI Conclusion_PL OddsChangePct;
    format Beta SE OR Lower_CI Upper_CI 10.4 P_value pvalue8.4
           Delta Delta_0 Delta_A Delta_B 6.2 OddsChangePct 8.2;
run;

/* Walidacja: 18 unikalnych konfiguracji, 8 wybranych, poprawne PU. */
proc sql noprint;
    select count(*), count(distinct SortKey), sum(Selected),
           sum(case when nmiss(Beta,SE,P_value,OR,Lower_CI,Upper_CI,SortKey)>0
                      or SE<=0 or P_value<0 or P_value>1
                      or Lower_CI<=0 or Lower_CI>OR or OR>Upper_CI
                      or abs(OR-exp(Beta))>1e-8
                    then 1 else 0 end)
      into :n03 trimmed, :unique03 trimmed, :selected03 trimmed, :bad03 trimmed
    from work.comparison03;
    select count(*) into :base03 trimmed from proj.mnar_summary where Delta=0;
    select count(*) into :match03 trimmed
    from proj.mi_summary as a, proj.mnar_summary as b
    where b.Delta=0 and nmiss(a.Beta,b.Beta,a.SE,b.SE,a.P_value,b.P_value,
        a.OR,b.OR,a.Lower_CI,b.Lower_CI,a.Upper_CI,b.Upper_CI)=0
        and max(abs(a.Beta-b.Beta),abs(a.SE-b.SE),abs(a.P_value-b.P_value),
        abs(a.OR-b.OR),abs(a.Lower_CI-b.Lower_CI),abs(a.Upper_CI-b.Upper_CI))<1e-6;
quit;
%macro validate03;
    %if &n03 ne 18 or &unique03 ne 18 or &selected03 ne 8 or &bad03 ne 0
        or &base03 ne 2 or &match03 ne 2 %then %do;
        %put ERROR: [B3-03] Niepoprawna tabela: N=&n03 unikalne=&unique03 wybrane=&selected03 bledy=&bad03 MAR=&base03 zgodne=&match03.;
        %abort cancel;
    %end;
    %put NOTE: [B3-03] KONTROLA OK: 18 konfiguracji, 8 wybranych, MAR zgodny.;
%mend;
%validate03;

proc sort data=work.comparison03 out=proj.comparison_b3;
    by SortKey;
run;
data proj.comparison_b3_selected;
    set proj.comparison_b3;
    where Selected=1;
run;

/* Oddzielny wydruk, bez nadpisywania PDF innych osob. */
options orientation=landscape;
ods pdf file="&path/04_wyniki_porownanie.pdf" notoc;
ods graphics on;
title 'B3: porownanie modeli - najwazniejsze scenariusze';
proc print data=proj.comparison_b3_selected noobs label;
    var Model Beta SE P_value OR Lower_CI Upper_CI Conclusion_PL;
    label Model='Model' Beta='Kontrast A-B' SE='SE' P_value='p-value'
          OR='OR A/B' Lower_CI='Dolna 95% PU' Upper_CI='Gorna 95% PU'
          Conclusion_PL='Wniosek';
run;

title 'B3: OR A/B oraz punktowe 95% przedzialy ufnosci';
proc sgplot data=proj.comparison_b3_selected noautolegend;
    highlow y=Model low=Lower_CI high=Upper_CI / lineattrs=(thickness=2);
    scatter y=Model x=OR / markerattrs=(symbol=circlefilled size=8);
    refline 1 / axis=x lineattrs=(pattern=shortdash color=gray);
    yaxis discreteorder=data reverse label='Model';
    xaxis min=0 max=2.2 label='Iloraz szans A/B (OR)' grid;
run;

title 'B3: pelna tabela porownawcza (bez duplikatow MAR)';
proc print data=proj.comparison_b3 noobs label;
    var Model Beta SE P_value OR Lower_CI Upper_CI Conclusion_PL;
    label Beta='Kontrast A-B' P_value='p-value' OR='OR A/B'
          Lower_CI='Dolna 95% PU' Upper_CI='Gorna 95% PU' Conclusion_PL='Wniosek';
run;
title;
ods pdf close;
options orientation=portrait;

/* Eksport z dokladnoscia wyzsza niz w wydruku. */
data work.export03;
    set proj.comparison_b3;
    format Beta SE P_value OR Lower_CI Upper_CI OddsChangePct best32.;
run;
proc export data=work.export03 outfile="&path/04_porownanie_pelne.csv"
    dbms=csv replace;
run;
%put NOTE: [B3-03] KONIEC - zapisano tabele porownawcze i PDF.;
