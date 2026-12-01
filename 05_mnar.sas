/* B3 - osoba 5, aspekt innowacyjny: analiza wrazliwosci MNAR. */
%let path=/workspaces/myfolder/B3;
%include "&path/05_common.sas";
ods pdf file="&path/05_wyniki_MNAR.pdf";
ods graphics on;

/* Kazdy scenariusz: 30 imputacji, 20 iteracji, to samo ziarno i model.
   COMMON: delta we wszystkich kanalach.
   DIFF: delta_A=t, delta_B=-t, delta_0=0 (scenariusz niekorzystny dla B). */
%macro scenario05(kind=,delta=,out=);
    %impute05(m=30,iter=20,kind=&kind,delta=&delta,out=work.imp05);
    %audit05(data=work.imp05,m=30);
    %fit05(data=work.imp05,m=30,out=work.result05);
    data &out;
        length Model $40 Scenario $8 Conclusion $24;
        set work.result05;
        Scenario="&kind";
        Delta=&delta;
        if Scenario='COMMON' then do;
            Delta_0=Delta; Delta_A=Delta; Delta_B=Delta;
        end;
        else do;
            Delta_0=0; Delta_A=Delta; Delta_B=-Delta;
        end;
        Model=cats('MNAR ',Scenario,' d=',put(Delta,best8.));
        if Delta=0 then Model='MAR (MI FCS, m=30)';
        if Upper_CI<1 then Conclusion='B higher, significant';
        else if Lower_CI>1 then Conclusion='A higher, significant';
        else Conclusion='Not significant';
        format Delta Delta_0 Delta_A Delta_B 6.2;
    run;
%mend;

/* Punkt MAR liczony tylko raz; uzywany w obu rodzinach scenariuszy. */
%scenario05(kind=COMMON,delta=0,out=work.mar05);
%macro grid05;
    %local i d;
    %do i=1 %to 8;
        %let d=%scan(-4 -2 -1 -0.5 0.5 1 2 4,&i,%str( ));
        %scenario05(kind=COMMON,delta=&d,out=work.common&i);
    %end;
    %do i=1 %to 8;
        %let d=%sysevalf(&i*0.5);
        %scenario05(kind=DIFF,delta=&d,out=work.diff&i);
    %end;
%mend;
%grid05;
data work.mar_diff05;
    set work.mar05;
    Scenario='DIFF';
run;
data proj.mnar_summary;
    set work.mar05 work.common1-work.common8 work.mar_diff05 work.diff1-work.diff8;
run;
proc sort data=proj.mnar_summary;
    by Scenario Delta;
run;

title 'B3: MNAR - wspolne przesuniecie logitu i scenariusz roznicowy';
proc print data=proj.mnar_summary noobs;
    var Scenario Delta Delta_0 Delta_A Delta_B Beta SE P_value OR Lower_CI Upper_CI Conclusion;
run;

title 'B3: wspolne przesuniecie logitu dla wszystkich kanalow';
proc sgplot data=proj.mnar_summary(where=(Scenario='COMMON'));
    band x=Delta lower=Lower_CI upper=Upper_CI / transparency=0.65;
    series x=Delta y=OR / markers;
    refline 1 / axis=y lineattrs=(pattern=shortdash);
    refline 0 / axis=x lineattrs=(pattern=dot);
    xaxis label='Wspolne delta';
    yaxis label='OR A/B i 95% PU' grid;
run;
title 'B3: scenariusz roznicowy (delta_A=t, delta_B=-t)';
proc sgplot data=proj.mnar_summary(where=(Scenario='DIFF'));
    band x=Delta lower=Lower_CI upper=Upper_CI / transparency=0.65;
    series x=Delta y=OR / markers;
    refline 1 / axis=y lineattrs=(pattern=shortdash);
    xaxis label='t (delta_A=t, delta_B=-t)' values=(0 to 4 by 0.5);
    yaxis label='OR A/B i 95% PU' grid;
run;

/* Pierwsze przekroczenia na siatce, nie dokladne punkty krytyczne.
   Rozrozniamy utrate istotnosci B, zmiane znaku, istotna przewage A. */
data work.tipping05;
    length Criterion $40;
    set proj.mnar_summary(where=(Scenario='DIFF'));
    retain prev 0 found_ci found_sign found_a 0;
    if not found_ci and Upper_CI>=1 then do;
        Criterion='Loss of significant B advantage';
        Grid_Lower=prev; Grid_Upper=Delta; found_ci=1; output;
    end;
    if not found_sign and Beta>=0 then do;
        Criterion='Point estimate changes direction';
        Grid_Lower=prev; Grid_Upper=Delta; found_sign=1; output;
    end;
    if not found_a and Lower_CI>1 then do;
        Criterion='Significant A advantage';
        Grid_Lower=prev; Grid_Upper=Delta; found_a=1; output;
    end;
    prev=Delta;
    keep Criterion Grid_Lower Grid_Upper OR Lower_CI Upper_CI;
run;
title 'B3: pierwsze przekroczenia na siatce t od 0 do 4';
proc print data=work.tipping05 noobs; run;
/* Brak danego kryterium w tabeli = nie osiagnieto go w badanej siatce. */

/* Eksport do czytelnego pliku i przekazania osobie 3. */
proc export data=proj.mnar_summary outfile="&path/05_mnar_summary.csv" dbms=csv replace;
run;
title;
ods pdf close;
