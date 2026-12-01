/* B3 - wspolne makra osoby 5. Nie uruchamiac samodzielnie. */
options obs=max nosyntaxcheck;
%let seed=20261125;
libname proj "&path";

%macro stop05(msg);
    %put ERROR: [B3-05] &msg;
    %abort cancel;
%mend;

%macro init05;
    %local n nm bad rc;
    %if not %sysfunc(exist(proj.b3)) %then %do;
        %stop05(Brak b3.sas7bdat w katalogu &path);
    %end;
    /* CONTACT moze byc znakowy (oryginal SAS) albo numeryczny (PROC IMPORT CSV).
       Zmieniamy nazwe zrodlowa, aby jawnie utworzyc znakowy CONTACT.
       Y_NEWDEPOSIT zawsze numeryczny. Dane zrodlowe pozostaja bez zmian. */
    data work.b3_05(drop=_raw_contact _raw_y _contact_num _bad05)
         work.check_input05(keep=R_Y _bad05);
        length contact $9 y_newdeposit 8;
        set proj.b3(rename=(contact=_raw_contact y_newdeposit=_raw_y));
        _contact_num=input(strip(vvalue(_raw_contact)), ?? best32.);
        contact=strip(vvalue(_raw_contact));
        if _contact_num=0 or _contact_num=1 or _contact_num=2 then
            contact=put(_contact_num,1.);
        y_newdeposit=input(strip(vvalue(_raw_y)), ?? best32.);
        R_Y=missing(y_newdeposit);
        Y_original=y_newdeposit;
        row_id=_n_;
        _bad05=0;
        if cmiss(contact,age,house_loan,poutcome,education)>0 then _bad05=1;
        if contact ne '0' and contact ne '1' and contact ne '2' then _bad05=1;
        if R_Y=0 and y_newdeposit ne 0 and y_newdeposit ne 1 then _bad05=1;
        if not missing(_raw_y) and R_Y=1 and strip(vvalue(_raw_y)) ne '.' then _bad05=1;
        output work.b3_05;
        output work.check_input05;
    run;
    %if &syserr>4 %then %do;
        %stop05(Blad przygotowania danych B3);
    %end;
    proc sql noprint;
        select count(*), sum(R_Y), sum(_bad05)
        into :n trimmed, :nm trimmed, :bad trimmed
        from work.check_input05;
        %let rc=&sqlrc;
    quit;
    %if &rc ne 0 %then %do;
        %stop05(Blad SQL podczas kontroli danych B3);
    %end;
    %if %length(%superq(n))=0 or %length(%superq(nm))=0 or %length(%superq(bad))=0 %then %do;
        %stop05(Brak wynikow kontroli danych B3);
    %end;
    %if &n ne 9992 or &nm ne 1469 or &bad ne 0 %then %do;
        %stop05(Niezgodna struktura danych B3: N=&n braki=&nm bledy=&bad);
    %end;
    %put NOTE: [B3-05] KONTROLA OK: N=&n braki=&nm bledy=&bad;
%mend;

/* Niektore wersje Workbench lokalizuja nazwe indeksu imputacji.
   Jesli standardowa nazwa nie istnieje, sprawdzamy pierwsza kolumne
   wedlug rozwiazania osoby 4, ale nie zmieniamy nazwy zmiennej wejsciowej. */
%macro normalize_imp05(data=);
    %local dsid idx nm typ rc orig idxorig;
    %let dsid=%sysfunc(open(&data,i));
    %if &dsid=0 %then %do;
        %stop05(Nie mozna otworzyc zbioru &data);
    %end;
    %let idx=%sysfunc(varnum(&dsid,_Imputation_));
    %let nm=%sysfunc(varname(&dsid,1));
    %let typ=%sysfunc(vartype(&dsid,1));
    %let rc=%sysfunc(close(&dsid));
    %if &idx=0 %then %do;
        %let orig=%sysfunc(open(work.b3_05,i));
        %if &orig=0 %then %do;
            %stop05(Brak zbioru wejsciowego do kontroli indeksu imputacji);
        %end;
        %let idxorig=%sysfunc(varnum(&orig,%superq(nm)));
        %let rc=%sysfunc(close(&orig));
        %if &typ ne N or &idxorig ne 0 %then %do;
            %stop05(Nie rozpoznano indeksu imputacji w &data);
        %end;
        %put NOTE: [B3-05] Zmiana nazwy %superq(nm) na _Imputation_.;
        proc datasets lib=work nolist;
            modify %scan(&data,2,.);
            rename %sysfunc(nliteral(%superq(nm)))=_Imputation_;
        quit;
    %end;
%mend;

/* FCS identyczna specyfikacja jak w 04_mi_mar.sas.
   R_Y, Y_original i row_id sa kopiowane, ale nie sa predyktorami. */
%macro impute05(m=30,iter=20,kind=MAR,delta=0,out=work.imp05);
    %local mi_rc;
    proc datasets lib=work nolist;
        delete %scan(&out,2,.);
    quit;
    ods exclude all;
    proc mi data=work.b3_05 nimpute=&m seed=&seed out=&out;
        class y_newdeposit contact house_loan poutcome education;
        fcs nbiter=&iter logistic(y_newdeposit = contact age house_loan poutcome education);
        var contact age house_loan poutcome education y_newdeposit;
        %if &kind=COMMON and %sysevalf(&delta ne 0) %then %do;
            mnar adjust(y_newdeposit(event='1') / shift=&delta);
        %end;
        %else %if &kind=DIFF and %sysevalf(&delta ne 0) %then %do;
            mnar adjust(y_newdeposit(event='1') / shift=&delta adjustobs=(contact='1'))
                 adjust(y_newdeposit(event='1') / shift=%sysevalf(-1*&delta) adjustobs=(contact='2'));
        %end;
    run;
    %let mi_rc=&syserr;
    ods exclude none;
    %if &mi_rc>4 or not %sysfunc(exist(&out)) %then %do;
        %stop05(Blad PROC MI: &kind delta=&delta m=&m);
    %end;
    %normalize_imp05(data=&out);
    proc sort data=&out;
        by _Imputation_;
    run;
%mend;

/* Kontrola kazdej imputacji: liczebnosc, unikalnosc ID, brak pozostalych
   brakow oraz brak zmian Y zaobserwowanego. */
%macro audit05(data=,m=);
    %local k bad rc;
    proc sql noprint;
        create table work.audit05 as
        select _Imputation_, count(*) as N, count(distinct row_id) as N_ID,
               sum(R_Y) as N_Imputed,
               sum(case when missing(y_newdeposit) or (y_newdeposit ne 0 and y_newdeposit ne 1)
                    then 1 else 0 end) as InvalidY,
               sum(case when R_Y=0 and y_newdeposit ne Y_original
                    then 1 else 0 end) as ChangedObserved
        from &data group by _Imputation_;
        select count(*), sum(case when N ne 9992 or N_ID ne 9992 or N_Imputed ne 1469
              or InvalidY ne 0 or ChangedObserved ne 0 then 1 else 0 end)
        into :k trimmed, :bad trimmed from work.audit05;
        %let rc=&sqlrc;
    quit;
    %if &rc ne 0 or %length(%superq(k))=0 or %length(%superq(bad))=0 %then %do;
        %stop05(Blad SQL podczas kontroli imputacji);
    %end;
    %if &k ne &m or &bad ne 0 %then %do;
        %stop05(Nieudana kontrola imputacji: m=&m grup=&k bledy=&bad);
    %end;
%mend;

/* Ten sam model analityczny i laczenie Rubina co u osoby 4. */
%macro fit05(data=,m=,out=work.fit05);
    %local k bad rc;
    proc datasets lib=work nolist;
        delete pe05 cov05 conv05 poolpe05 poolvar05 %scan(&out,2,.);
    quit;
    ods exclude all;
    ods output ParameterEstimates=work.pe05 CovB=work.cov05 ConvergenceStatus=work.conv05;
    proc logistic data=&data;
        by _Imputation_;
        class contact(ref='2') house_loan(ref='yes') poutcome(ref='unknown') / param=ref;
        model y_newdeposit(event='1') = contact age house_loan poutcome / covb;
    run;
    ods output close;
    %if not %sysfunc(exist(work.conv05)) or not %sysfunc(exist(work.pe05))
       or not %sysfunc(exist(work.cov05)) %then %do;
        ods exclude none;
        %stop05(Brak wynikow PROC LOGISTIC);
    %end;
    proc sql noprint;
        select count(*), sum(case when Status ne 0 then 1 else 0 end)
        into :k trimmed, :bad trimmed from work.conv05;
        %let rc=&sqlrc;
    quit;
    %if &rc ne 0 or %length(%superq(k))=0 or %length(%superq(bad))=0 %then %do;
        ods exclude none;
        %stop05(Blad kontroli zbieznosci modeli);
    %end;
    %if &k ne &m or &bad ne 0 %then %do;
        ods exclude none;
        %stop05(Brak zbieznosci co najmniej jednego modelu LOGISTIC);
    %end;
    ods output ParameterEstimates=work.poolpe05 VarianceInfo=work.poolvar05;
    proc mianalyze parms(classvar=classval)=work.pe05 covb(effectvar=stacking)=work.cov05;
        class contact house_loan poutcome;
        modeleffects intercept contact age house_loan poutcome;
    run;
    ods output close;
    ods exclude none;
    %if not %sysfunc(exist(work.poolpe05)) or not %sysfunc(exist(work.poolvar05)) %then %do;
        %stop05(Brak wynikow PROC MIANALYZE);
    %end;
    data &out;
        merge work.poolpe05(where=(lowcase(Parm)='contact' and strip(contact)='1')
              keep=Parm contact NImpute Estimate StdErr LCLMean UCLMean Probt DF
              rename=(Estimate=Beta StdErr=SE Probt=P_value))
              work.poolvar05(where=(lowcase(Parm)='contact' and strip(contact)='1')
              keep=Parm contact BetVar WinVar TotVar RIVar FracMiss RelEff);
        M=NImpute;
        OR=exp(Beta);
        Lower_CI=exp(LCLMean);
        Upper_CI=exp(UCLMean);
        MCSE=sqrt(BetVar/M);
        keep M Beta SE P_value OR Lower_CI Upper_CI DF BetVar WinVar TotVar RIVar FracMiss RelEff MCSE;
        format Beta SE OR Lower_CI Upper_CI MCSE 10.4 P_value pvalue8.4
               RIVar FracMiss RelEff percent9.2;
    run;
    proc sql noprint;
        select count(*) into :k trimmed from &out
        where M=&m and nmiss(Beta,SE,P_value,OR,Lower_CI,Upper_CI,FracMiss)=0;
    quit;
    %if &k ne 1 %then %do;
        %stop05(Nieprawidlowy wynik kontrastu A vs B);
    %end;
%mend;

%init05;
