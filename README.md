# B3 – uporządkowana wersja kodu

Status: zmiany organizacyjne i nowy moduł punktu 1, jeszcze niewykonane w SAS Workbench. Dotychczasowe wydruki i raporty pozostają ważne jako wyniki poprzedniej wersji. Nie deklarujemy odtworzenia nowych skryptów bez uruchomienia.

## Instalacja (bez ryzyka utraty dotychczasowych wyników)

1. Zachowaj istniejący folder B3 bez zmian (lub zrób pełną kopię). Pobierz skrypty SAS z repozytorium i umieść je wraz z przekazanym osobno zbiorem `b3.sas7bdat` (danych nie publikujemy w repozytorium) do `/workspaces/myfolder/B3_uporzadkowany` (zalecane do testu) albo do docelowego `/workspaces/myfolder/B3` po wykonaniu kopii.
2. W `00_run_all.sas` zmień jedynie `%let path=...;` na właściwy katalog, jeśli testujesz w nowym folderze. Uruchom cały skrypt w świeżej sesji SAS Workbench. Nie uruchamiaj `05_common.sas` bezpośrednio.
3. Jeśli chcesz wykonać tylko wybrany moduł w innym folderze, w tej samej sesji ustaw wcześniej `%let path=/workspaces/myfolder/B3_uporzadkowany;` i wykonaj wybrany skrypt. W świeżej sesji bez ustawionej ścieżki moduły domyślnie używają B3. Nie mieszaj w jednej sesji starych i nowych skryptów.

## Kolejność

| Skrypt | Wydruk / rola |
|---|---|
| 00_setup.sas | Wspólne dane, seed i walidacja; bez PDF |
| 01_struktura.sas | 01_wyniki_struktura.pdf (nowy, uzupełniający pkt 1) |
| braki.sas | 02_wyniki_mechanizm.pdf |
| 03_mcar.sas | 03_wyniki_MCAR.pdf |
| 04_mi_mar.sas | 04_wyniki_MAR.pdf |
| 05_diagnostyka.sas | 05_wyniki_diagnostyka.pdf |
| 05_mnar.sas | 05_wyniki_MNAR.pdf |
| 03_podsumowanie.sas | 04_wyniki_porownanie.pdf (po MNAR) |

## Zmiany

- Źródłem jest przekazany oryginalny `b3.sas7bdat`, zgodny wartościami z `b3.csv`. Nie importujemy CSV do `proj.b3` i nie modyfikujemy pliku źródłowego.
- `00_setup.sas` tworzy `proj.dane` ze znormalizowanymi CONTACT i Y, stosując walidację z działającego modułu 05. Seed = 20261125. Każdy moduł korzysta z setupu, a osoba 5 dopisuje tylko row_id i Y_original w WORK. Nie zmieniono list zmiennych, kolejności VAR w PROC MI, liczby imputacji i iteracji, kategorii referencyjnych, estymacji, siatki MNAR ani kryteriów porównania.
- Setup nie otwiera ODS PDF. Każda analiza ma własny PDF. `00_run_all.sas` przekazuje jedną ścieżkę i ustala kolejność (podsumowanie na końcu).
- Nowy skrypt punktu 1 obejmuje MEANS, UNIVARIATE, histogram, boxplot, częstości i wykresy cech skokowych, odsetek Y=1 wśród znanych odpowiedzi, braki według kanału i PROC MI NIMPUTE=0. Nie zastępuje materiałów Osoby 1, jeśli już je przygotowała.

## Czego jeszcze nie zmieniono

Nie dodano ESTIMATE/LSMEANS do MCAR, dodatkowego modelu MAR z CONTACT=0, formalnego śladu iteracji Y ani IPW. To osobne decyzje analityczne; nie są konieczne do uporządkowania ścieżek. Nadal należy potwierdzić zakres materiałów Osoby 1, raport Osoby 4 i Git. Złożenie końcowego raportu i niezależny test odtwarzalności pozostają po stronie zespołu. Opcjonalne skrypty testu i kontroli referencji nie wchodzą w skład repozytorium. Zapis PDF i zbiorów o istniejących nazwach może je nadpisać. Nie ma oryginalnej treści polecenia prowadzącego.
