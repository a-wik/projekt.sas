/* Model MCAR */
/* 1. Wczytanie wspolnej konfiguracji */

%let path = /workspaces/myfolder/B3;
%include "&path/00_setup.sas";

/* 2. Weryfikacja struktury danych */

title "Struktura zbioru danych";

proc contents data=proj.dane;
run;

/* 3. Kontrola brakow danych */

title "Rozklad brakow zmiennej celu";

proc freq data=proj.dane;
    tables R_Y y_newdeposit / missing;
run;

/* 4. Kontrola kategorii zmiennych */

title "Kategorie zmiennych objasniajacych";

proc freq data=proj.dane;
    tables contact house_loan poutcome / missing;
run;

/* 5. Wybor kompletnych obserwacji */

data proj.mcar;
    set proj.dane;

    if cmiss(y_newdeposit, contact, age,
             house_loan, poutcome) = 0;
run;

/* 6. Estymacja modelu MCAR - CONTACT = 0 */

title "Model MCAR - kategoria referencyjna CONTACT=0";

proc logistic data=proj.mcar;

    class contact (ref='0')
          house_loan (ref='yes')
          poutcome (ref='unknown')
          / param=ref;

    model y_newdeposit(event='1') =
          contact age house_loan poutcome
          / clodds=wald;

    ods output
        ParameterEstimates=proj.mcar_params
        CLOddsWald=proj.mcar_odds;

run;

/* 7. Bezposrednie porownanie kanalow A i B */

title "Model MCAR - porownanie kanalow A i B";

proc logistic data=proj.mcar;

    class contact (ref='2')
          house_loan (ref='yes')
          poutcome (ref='unknown')
          / param=ref;

    model y_newdeposit(event='1') =
          contact age house_loan poutcome
          / clodds=wald;

    ods output
        ParameterEstimates=proj.mcar_params_ab
        CLOddsWald=proj.mcar_odds_ab;

run;

/* 8. Zamkniecie wydruku PDF */
/* Wyswietlenie parametrow modelu */

title "Parametry modelu MCAR";

proc print data=proj.mcar_params noobs;
run;

/* Parametry modelu A vs B */

title "Parametry modelu MCAR - A vs B";

proc print data=proj.mcar_params_ab noobs;
run;

/* Ilorazy szans */

title "Ilorazy szans MCAR - A vs B";

proc print data=proj.mcar_odds_ab noobs;
run;

/* podsumowanie mcara*/

data proj.mcar_summary;
    length Model $40;
    set proj.mcar_params_ab;

    where Variable = 'contact'
          and ClassVal0 = '1';

    Model = 'MCAR';

    Beta = Estimate;
    SE = StdErr;
    P_value = ProbChiSq;

    OR = exp(Beta);

    Lower_CI = exp(Beta - probit(0.975)*SE);
    Upper_CI = exp(Beta + probit(0.975)*SE);

    keep Model Beta SE P_value OR
         Lower_CI Upper_CI;

    format Beta SE 10.4
           P_value pvalue8.4
           OR Lower_CI Upper_CI 10.4;
run;

title "Podsumowanie kontrastu A vs B - MCAR";

proc print data=proj.mcar_summary noobs;
run;

title;
ods pdf close;