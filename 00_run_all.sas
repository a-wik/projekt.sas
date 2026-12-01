/* B3 - glowny program do odtworzenia wynikow.
   Uruchom w nowej sesji Workbench, po umieszczeniu plikow w jednym folderze. */
%let path=/workspaces/myfolder/B3;  /* JEDYNA SCIEZKA DO ZMIANY */
%let syscc=0;
options obs=max nosyntaxcheck;
%macro run_b3(module);
    %put NOTE: [B3] START &module;
    %include "&path/&module";
    %if &syscc>4 %then %do;
        %put ERROR: [B3] Przerwano po &module, SYSCC=&syscc.;
        %abort cancel;
    %end;
    %put NOTE: [B3] KONIEC &module, SYSCC=&syscc.;
%mend;
%run_b3(01_struktura.sas);
%run_b3(braki.sas);
%run_b3(03_mcar.sas);
%run_b3(04_mi_mar.sas);
%run_b3(05_diagnostyka.sas);
%run_b3(05_mnar.sas);
%run_b3(03_podsumowanie.sas);
%put NOTE: [B3] ZAKONCZONO WSZYSTKIE MODULY. Sprawdz log oraz wydruki wynikow.;
