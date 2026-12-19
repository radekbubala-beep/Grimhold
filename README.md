# Grimhold

Godot 4.7, GDScript. Gra solo i kooperacja dla maksymalnie czterech osób. Dźwięki i muzyka w `audio/` powstały w ElevenLabs. Scena startowa to `scenes/main_menu.tscn` (F5 w edytorze).

## Wygląd postaci

**Projekt do oceny wizualnej.** [Bazowy model dorosłego mężczyzny w Blenderze](art/base_man/Grimhold.blend) zachowuje pozę A i dotychczasowe proporcje. Główna siatka obejmuje ciało i lnianą bieliznę. Grupy wierzchołków wyznaczają obszary pod przyszły szkielet i wyposażenie. [Trzy widoki](art/base_man/views.jpg) pokazują sylwetkę, a zbliżenia pozwalają ocenić [oczy, brwi i brodę](art/base_man/face.png), [fryzurę od tyłu](art/base_man/crown.png) oraz [dłonie, stopy, klatkę piersiową i splot lnu](art/base_man/details.jpg).

[Porównanie twarzy z przodu i z profilu](art/base_man/head.jpg) pokazuje rzeźbę policzków, nosa, ust i żuchwy. W dolnym rzędzie ukryto fryzurę i brodę tego samego modelu. [Zbliżenie oczu](art/base_man/eyes.png) pokazuje kształt powiek, brwi i krótkie rzęsy.

[Studium głowy według trzech widoków](art/base_man/HeadStudy.blend) zachowuje geometrię ciała poza głową. Klatki 1–3 przełączają kamery na przód, profil i widok trzy czwarte. Każda kamera ma osadzony obraz odniesienia, który można włączyć w Background Images. [Porównanie](art/base_man/HeadComparison.png) pokazuje u góry referencję, a pod nią rendery z Blendera.

[Zbliżenie trzy czwarte](art/base_man/HeadDetail.png) pokazuje przebudowany kąt żuchwy, łuki jarzmowe, małżowiny i powieki. Materiał skóry w Blenderze lokalnie wykorzystuje kolor z osadzonych referencji, zwłaszcza wewnątrz ucha. Studium pozostaje oddzielone od modelu używanego w grze.

[Podgląd w dolinie](art/base_man/valley.png) i [zbliżenie w grze](art/base_man/valley_close.png) pochodzą z osobnej sceny Godota z ziarnem 42. Uruchom ją z katalogu projektu poleceniem `godot --path . res://art/base_man/preview.tscn`. Przeciąganie lewym przyciskiem obraca kamerę, kółko zmienia odległość, Home resetuje widok, a Esc zamyka podgląd. Scena wczytuje [GLB](art/base_man/Grimhold.glb) i generuje brakujące mipmapy płótna. Gra nadal korzysta z dotychczasowych postaci.

W menu **Postać** wybierasz kobietę lub mężczyznę, odcień skóry, fryzurę, zarost i kolor włosów. Przeciągnij model, aby go obrócić. Kółko myszy przybliża twarz. **Zapisz** zachowuje wygląd w `user://avatar.cfg` dla wszystkich klas i przekazuje go drużynie w lobby.

Nowe podejście zaczynasz boso w lnianej koszulce i spodenkach. Pod **Tab** obok plecaka możesz obracać postać i oglądać każdy element zbroi na obu dostępnych poziomach. Nakrycie głowy zakrywa fryzurę, a po zdjęciu rękawic znów widać dłonie także w pierwszej osobie.

## Drewniane fortyfikacje

Deski i belki mają zróżnicowane odcienie, sęki, drobne pęknięcia i ciemniejsze podstawy. Wiązania pokazują skręt włókien, a okucia są z matowego żelaza. Scena `tests/timber_view.tscn` pokazuje twierdzę od zbliżenia bramy po widok czterech wież. Porównania pokazują poprzedni wygląd po lewej i obecny po prawej — [dzień](docs/timber/day-60.jpg), [noc](docs/timber/night-60.jpg), [brama](docs/timber/day-20.jpg) i [wiązania](docs/timber/day-0.jpg).

## Pierwszy dzień i produkcja

Najpierw zbierz gałęzie i kamyki. Na siekierę, kilof i jedyny młotek potrzeba łącznie 14 drewna i 12 kamieni. Pod Tab narzędzia powstają kolejno po 2,5 s i trafiają do plecaka. Ustawienie artefaktu rozpoczyna dzień, wycinkę i wydobycie.

Każde stanowisko ma własną, wspólną dla drużyny kolejkę na 16 zleceń. Klawisz E otwiera stanowisko. Składniki z plecaka i pobliskich skrzyń są pobierane przy zleceniu. Pasek pokazuje postęp pierwszej pracy. Najedź na kolejkę, by zobaczyć listę. Przycisk **Odbierz** zabiera gotowe partie. Produkcja trwa po odejściu od stanowiska i przez całą noc. Drugi egzemplarz pracuje równolegle. Po zniszczeniu wypadają gotowe produkty i składniki niezakończonych prac.

Piec i warsztat skórniczo-tkacki słychać podczas pracy w promieniu 11 m. Cztery przestrzenne nagrania ElevenLabs Sound Effects v3 odpowiadają wypalaniu węgla, wytopowi żelaza, tkaniu i wyprawianiu skóry. Po zakończeniu ostatniego zlecenia stanowisko cichnie.

| Stanowisko | Praca | Czas |
|---|---|---|
| Piec | 2 drewna → 1 węgiel drzewny | 10 s |
| Piec | 2 rudy żelaza i 1 węgiel → 1 sztabka | 18 s |
| Warsztat skórniczo-tkacki | 1 surowa skóra → 1 wyprawiona skóra | 25 s |
| Warsztat skórniczo-tkacki | 2 włókna → 1 tkanina | 20 s |
| Warsztat skórniczo-tkacki | Utwardzanie skóry lub wzmacnianie tkaniny | 15 s |
| Alchemia | Magiczny pył lub nasycanie tkaniny | 15 s |
| Alchemia | Mikstura | 7 s |
| Warsztat | 20 strzał | 5 s |
| Warsztat, kuźnia lub alchemia | Szary lub zielony element wyposażenia | 8 lub 20 s |

Zielone wyposażenie powstaje z surowców i półproduktów klasowych. Możesz je wykonać od razu po zgromadzeniu składników i postawieniu odpowiednich stanowisk, także przed pierwszą nocą.

Budowla działa od razu po kliknięciu. Host sprawdza miejsce i pobiera materiały jeden raz. Deski, belki i okucia wskakują na miejsce podczas animacji. W tym czasie można już korzystać ze stanowiska, otworzyć drzwi lub chodzić po podłodze. Odstęp między postawieniami wynosi 0,55–1,50 s na gracza. Drewniana ściana kosztuje 24 drewna i pozwala postawić kolejny element po 1,15 s. Nocą można naprawiać.

W dzień podczas gry solo w menu pauzy wybierz **Zapisz i wyjdź**. Jednorazowy zapis wznawiasz przez **Graj → Wznów solo**. Gra przechowuje jeden zawieszony dzień na profil. Po wznowieniu można zapisać go ponownie. Zegar i kolejki są zatrzymane poza grą. Po świcie najpierw odbierz nagrodę. Wyjście przez **Opuść podejście** nadal kończy grę i rozlicza wynik.

## Sprawdzenie balansu solo

W próbach bez trwałych ulepszeń każda klasa broniła artefaktu za 11 drewnianymi ścianami z jednym otwartym wejściem i dwoma kompletami kolców. Bot miał szary zestaw i dwie mikstury życia. Łucznik dostał 140 strzał, a mag cztery mikstury many. Bot walczył aktywnie, nie naprawiał ścian. Każda wygrana trwała 300 sekund.

| Klasa | Drewno / kamień / włókno / zioła | Przygotowania | Z drugim obwodem | Wygrane | Najniższe PŻ serca w wygranych |
|---|---|---|---|---|---|
| Wojownik | 365 / 32 / 23 / 12 | 8:13–8:51 | 15:53–16:39 | 4/4 | 375–462 |
| Łucznik | 366 / 15 / 33 / 12 | 9:03–9:22 | 16:48–17:12 | 2/4 | 299–337 |
| Mag | 352 / 12 / 28 / 16 | 8:03–8:49 | 15:48–16:41 | 4/4 | 452–490 |

Czasy przygotowań to szacunki dla map 452, 231 i 719. Narzędzia powstają przed uruchomieniem zegara. Trasa łączy najbliższe potrzebne zasoby prostymi odcinkami. Model przyjmuje 1,25 s obsługi na zasób, 3 s na wycelowanie i ustawienie kolejnego elementu (wliczając odstęp między kliknięciami) i 25 s obsługi stanowisk. Wykorzystuje pomiary trafień w słabe punkty (10,65 s na drzewo i 11,30 s na skałę). Tkanie zachodzi równolegle ze zbieraniem. Drugi obwód to kolejnych 20 ścian. Dwie porażki łucznika nastąpiły po 189 i 235 s. Cztery próby na klasę dają orientacyjne porównanie.

Sceny testowe uruchamiaj na osobnym profilu danych Godota, ponieważ zapisują wyniki. `tests/early_game.tscn` sprawdza produkcję, zapis, koszty i wytwarzanie zielonego zestawu z przygotowanych półproduktów przed pierwszą nocą. `tests/equipment.tscn` sprawdza drogę od surowców do wyposażenia. Do pełnych prób obrony służy `godot --headless --fixed-fps 60 res://tests/balance.tscn -- archer 4 0 fort`, także dla `warrior` i `mage`. Test `tests/raid_pressure.tscn` opróżnia pole co 15 s pierwszej nocy i sprawdza obecność wrogów w każdym z 18 000 kroków symulacji.

## Zachowanie przeciwników podczas oblężenia

Host wyznacza drogi z uwzględnieniem rozmiaru potworów, przeszkód i otwartych przejść. Taran, Kolos i ghule z parzystym identyfikatorem idą na serce, również po trafieniu. Pozostałe ghule i łucznicy mogą ścigać gracza przez 6 s do 16 m od serca. Wilki mają 10 s i 24 m. Po wyczerpaniu czasu potwór wraca do ataku na twierdzę przez co najmniej 7 s. Łucznik sprawdza tor strzały przy zwolnieniu cięciwy.

Test `tests/raid_ai.tscn` obejmuje obejście fortu, wyłom, ostrzał i pościg. Test sieciowy `tests/raid_coop.tscn` uruchamia się w dwóch procesach z argumentami `-- host` i `-- client`.

## Szary i zielony ekwipunek

[Sześć par i uniwersalny młotek](art/kit/Grimhold.jpg) · [Siekiera](art/kit/axe.jpg) · [Kilof](art/kit/pick.jpg) · [Młotek](art/kit/hammer.jpg) · [Miecz](art/kit/sword.jpg) · [Tarcza](art/kit/shield.jpg) · [Łuk](art/kit/bow.jpg) · [Kostur](art/kit/staff.jpg)

Młotek nie ma poziomów rzadkości. Szary miecz ma smukłe, wyszczerbione ostrze z krzemienia i drewnianą gardę. Szary sprzęt ma łupany kamień, nieregularne drewno i jasne wiązania z włókien. Zielony wyróżniają żelazne okucia, nity, równe drewno i skórzane uchwyty. Oba widoki korzystają z tych samych siatek w `models/kit`. Zmiana odległości nie przełącza ich na uproszczone wersje. Łuk ugina się podczas naciągania, a kryształ kostura reaguje na zaklęcia.

Siatki można odtworzyć z katalogu projektu poleceniami `python tools/art/kit.py` (NumPy) i `godot --headless --script tools/art/bake_kit.gd`. Scena `tools/art/kit_preview.tscn` zapisuje ujęcia z płynnego oddalania w `build/kit`.

## Menu główne

Nocną warownię otaczają drzewa i poruszające się na wietrze runo. Pochodnie oświetlają bramę, a światło przeklętego serca pulsuje we mgle. Poziomy ruch myszy płynnie przesuwa kamerę i zmienia kierunek spojrzenia. Po opuszczeniu okna kadr wraca do środka. Logo oraz przyciski pozostają na miejscu.

- **Graj** prowadzi do wyboru klasy solo lub kooperacji. W kooperacji możesz założyć grę albo dołączyć przez adres IP.
- **Progresja** łączy maestrie klas i stałe drzewko konta. Widać tu sumę wolnych punktów maestrii i dostępny popiół dusz.
- **Kronika** pokazuje rekord, popiół oraz do 50 ostatnich podejść z aktywnego profilu. Korzysta z dotychczasowych zapisów.
- **Ustawienia** udostępniają czułość myszy, pole widzenia, głośność, muzykę, efekty i pełny ekran.
- **Wyjdź** zamyka grę.

Strzałki zmieniają zaznaczenie, Enter otwiera zakładkę, a Esc cofa o poziom. Wyjście z ustawień zapisuje zmiany. Tylko wersja deweloperska ma w lewym dolnym rogu **Dev Tools** z poligonem i przełącznikiem profilu.

Scenę buduje `scripts/ui/title_stage.gd` z tych samych modeli, oświetlenia i roślinności co dolina. W `scripts/ui/title_style.gd` są wspólne elementy stylu dla kolejnych ekranów, w tym grafitowe panele, złote ornamenty i typografia. [Logo](assets/menu/grimhold.svg) oraz [krój Cinzel](assets/menu/OFL.txt) są dołączone do gry.

Test nawigacji i ruchu kamery uruchamia polecenie `godot --headless --fixed-fps 60 res://tests/menu.tscn`.

## Światło w dolinie

Przed postawieniem artefaktu trwa świt. Wschodzące słońce rozświetla chłodną mgłę, w południe wędruje nad południową część doliny, a wieczorem rzuca długie cienie na wschód. Nocą księżyc oświetla polany i krawędzie drzew. Magiczna mgła skraca widoczność, a krwawy księżyc barwi niebo i światło na czerwono.

Chmury przesuwają się na dwóch wysokościach. W rendererze Forward+ światło rozprasza się w zagajnikach i przy ziemi do 18 m od kamery. Cienie koron wyznaczają położenie promieni. Dalsze plany rozdziela mgła zależna od odległości. Niebo i oświetlenie korzystają z jednego zegara i jednego światła kierunkowego.

<details>
<summary>Porównanie oświetlenia w pięciu ujęciach</summary>

Każda para pokazuje ten sam kadr na mapie o ziarnie 452 i tym samym etapie cyklu. W poprzedniej wersji świt korzystał z ustawień dnia.

| Pora i miejsce | Przed | Po |
| --- | --- | --- |
| Świt | ![Świt przed zmianą](docs/lighting/east-dawn-before.webp) | ![Świt nad skałami](docs/lighting/east-dawn-after.webp) |
| Dzień | ![Dzień przed zmianą](docs/lighting/west-day-before.webp) | ![Chmury nad polaną](docs/lighting/west-day-after.webp) |
| Zachód | ![Zachód przed zmianą](docs/lighting/west-dusk-before.webp) | ![Długie cienie o zachodzie](docs/lighting/west-dusk-after.webp) |
| Noc | ![Noc przed zmianą](docs/lighting/glade-night-before.webp) | ![Polana w świetle księżyca](docs/lighting/glade-night-after.webp) |
| Pod koronami | ![Las przed zmianą](docs/lighting/canopy-afternoon-before.webp) | ![Popołudniowe promienie w lesie](docs/lighting/canopy-afternoon-after.webp) |

```sh
godot --headless --fixed-fps 60 res://tests/sky_cycle.tscn
godot --fixed-fps 60 res://tests/sky_shots.tscn -- res://build/sky_shots
godot --disable-vsync res://tests/sky_shots.tscn -- res://build/sky_shots bench
```

</details>

## Ręce i pozyskiwanie surowców w FPP

Barki podążają za ruchem tułowia, a łokcie wyznacza dwukościowy układ IK. Przy patrzeniu w dół ręce kołyszą się naprzemiennie. Siekiera i kilof mają dwa stałe punkty chwytu na jednym trzonku. Siekiera cofa się szeroko po prawej stronie, przechodzi poprzecznie przez cel i wychodzi z nacięcia bocznym ruchem. Kilof wędruje wysoko nad linię wzroku, opada stromo i wraca krótszym ruchem w górę. Dłonie prowadzą zamach, a głowica przyspiesza tuż przed kontaktem. Trafienie na chwilę zatrzymuje ruch narzędzia i wywołuje odrzut. Kamera obraca się lekko wokół osi celowania. Czas gry i kierunek celowania pozostają bez zmian.

Trafienie następuje po 0,22 s, kolejne użycie jest możliwe po 0,65 s, a koszt wynosi 5 punktów kondycji. Nacięcie na korze i błękitne pęknięcie na skale wskazują słabe punkty. Przy uderzeniu widać drzazgi lub okruchy i pył. Nagrania kontaktu z drewnem i skałą pochodzą z ElevenLabs Sound Effects v3.

Test ruchu, chwytu i serii uderzeń uruchamia polecenie `godot --headless --fixed-fps 30 res://tests/harvest.tscn`. Nagranie można wykonać przez `godot --fixed-fps 30 --write-movie build/harvest.avi res://tests/harvest.tscn`.

## Wyposażenie osady

Warsztat ma imadło i drewniany pobijak, kuźnia kamienne palenisko z kowadłem, a stół alchemiczny
miedziany kociołek i półkę z fiolkami. Skrzynię wyróżniają łukowe wieko, żelazne pasy i mosiężny zamek.
Każdy model korzysta z jednej siatki i materiału sosnowych modułów. Modele można wygenerować ponownie
poleceniem `godot --headless res://tools/art/furniture.tscn`.

## Ustawianie budowli

Podgląd i serwer sprawdzają obrócone obrysy elementów, także na poligonie i przy budowaniu z Alt.
Schody wymagają miejsca na cały bieg. Podłoga przedłużana w bok musi stykać się z sąsiednią
płytą całą krawędzią. Sam narożnik nie przenosi obciążenia.
Skrzynia i stacje muszą stać na ziemi lub na pełnej podstawie
z podłóg albo płaskich dachów. Mogą stać na styku kilku płyt. Wyposażenie nie podpiera innych
elementów. Fundamenty uwzględniają łagodne nierówności doliny. Po rozbiórce gra ponownie sprawdza podparcie.

## Nocne najazdy

Dzień trwa 15 minut, a obrona trwa pełne 5 minut aż do świtu.
Po wybiciu grupy natychmiast wyruszają posiłki. Ich odstępy maleją w ciągu nocy.
Niezależnie od nich nadchodzą nieregularne szturmy, pod koniec z kilku stron.
Ostatni duży oddział ma 30 sekund na dotarcie do celu, a posiłki ruszają do świtu.
Przy dużej liczbie żywych wrogów posiłki ustają, obowiązuje limit 45 przeciwników.
Liczba graczy nie wpływa na plan ani statystyki. Zdrowie i tempo są testowe.

Pierwszej nocy nadchodzą cztery szturmy po 3, 3, 4 i 5 wrogów. W dwóch ostatnich pojawia się po jednym szkieletowym łuczniku. Resztę oraz posiłki stanowią ghule. Posiłki ruszają średnio co 9–6 s przy docelowej liczbie 3–5 aktywnych wrogów. Szturmy mogą przekroczyć ten poziom. Wyposażenie i liczba graczy nie zmieniają trudności.
Wilki, Tarany i Rogaty Kolos mogą pojawić się od drugiej nocy.
Łucznik zachowuje identyfikator `spitter` dla sieci i punktacji. Naciąga cięciwę
i wypuszcza widoczną bursztynową strzałę. Wilk ma identyfikator `stalker`.
Modele w `scripts/world/monster_rig.gd` współdzielą siatki części ciała.
Ruch kończyn zależy od przebytej drogi, a zamach od czasu ataku w bestiariuszu.
Zbieranie kamyków, gałęzi, ziół i włókna ma osobne odgłosy materiałów, bez dodatkowego sygnału łupu. Kilof ma krótki, przytłumiony odgłos kamienia.

Nowe dźwięki i zamienniki w Grimhold zawsze tworzymy w ElevenLabs. Zmiana wyposażenia,
pełny naciąg, trafienie, wydobycie, rozpad skały i budowa korzystają z nagrań Sound Effects v3.
Ostatnie uderzenie kilofa odtwarza tylko rozpad skały, a informacja o zebraniu surowca pozostaje na ekranie.

Każdy gatunek ma własne ostrzeżenie i odgłos śmierci z ElevenLabs Sound Effects v3.
Rogaty Kolos upuszcza 6 kryształów, 6 rudy żelaza i 3 surowe skóry.

## Game feel — wojownik

Miecz trafia po około 0,25 s. Kolejne cięcia zmieniają kierunek. Przez pierwsze 0,46 s
wojownik wolniej się porusza i nie może zasłonić się tarczą. Ostrze sięga 2,25 m
od gracza do krawędzi celu i trafia jednego najbliższego wroga w łuku.
Pierwszej nocy ghul (56 PŻ) i szkieletowy łucznik (52 PŻ) padają po dwóch cięciach zwykłym mieczem, dwóch w pełni naciągniętych strzałach w tułów lub trzech pociskach zwykłej różdżki. Na początku zdrowie tych wrogów rośnie o 6 PŻ za noc. Siła ataku rośnie od 50% podstawy o 13 punktów procentowych co noc do siódmej. Potem obowiązuje krzywa późnej gry.
Pełny zwykły pancerz daje 8 PŻ i 5% redukcji, zielony 18 PŻ i 15%.
Mikstura życia przywraca 35 PŻ raz na 12 s. Mana i wigor są niezależne.
Pierwszej nocy ghul zadaje 12 obrażeń przed redukcją i 9,6 budowlom. Strzała szkieletu zadaje 9 obrażeń.
Bez napraw drewniana ściana pada po 23 takich ciosach, kamienna po 63.
Zwykły przeciwnik kończy zamach krokiem w ustalonym kierunku. Można zejść mu z drogi.

Podnieś tarczę (PPM) w ostatnich 160 ms przed bezpośrednim ciosem wręcz z przodu.
Idealny blok zatrzymuje jeden cios bez utraty zdrowia i kondycji, a napastnika ogłusza
na 1,15 s. Okno odnawia się po 0,55 s i wymaga ponownego podniesienia tarczy.
Przytrzymanie PPM daje zwykły blok. Pociski, ataki obszarowe i bossowie nie podlegają
parowaniu. Talent Odbicie zadaje 20 obrażeń i pozwala także zwykłym blokiem ogłuszyć
przeciwnika walczącego wręcz na 0,6 s.

## Pomysły i zasady (aktualizowane przy każdej zmianie)

- **Wygładzanie modeli.** Na zaokrąglonych powierzchniach zachowujemy płynne przejścia cieniowania bez widocznych kwadratowych łat. Sprawdzamy je w dużym zbliżeniu także w modelach low-poly.
- **Spójność modeli przy oddalaniu (15.12.2026).** Kora, pęknięcia, mech, roślinność i sylwetka pozostają częścią modelu; LOD nie może ich nagle usuwać po lekkim oddaleniu kamery. Drzewa i skały zachowują pełną siatkę. Gałęzie mają miękkie zacienienie kontaktowe dopasowane do ich kształtu, rzutowane tylko na teren i usuwane razem z zebranym patykiem. Każdy nowy model sprawdzamy z bliska i podczas płynnego oddalania.
- **Pętla gry.** W dzień zbierasz i budujesz, nocą bronisz przeklętego artefaktu. Po przegranej zostaje popiół dusz i maestria.
- **Proporcje budowli (14.12.2026).** Kapsuła gracza ma 1,70 m. Podłoga ma 2,50 × 2,50 m i 15 cm grubości,
  ściana 2,50 × 2,75 m i 30 cm grubości w drewnie. Mur i strzelnica łączą się z nią na tych samych narożnikach.
  Drzwi (26 drewna) dają przejście 1,40 × 2,20 m nad podłogą, duża brama (32 drewna) otwiera oba skrzydła
  na 2,50 × 2,45 m. Na gołej ziemi jest o 15 cm więcej miejsca nad głową. Oba wejścia obsługuje E.
  Schody mają 1,55 m szerokości i 13 stopni. Na podłodze celownik płynnie przesuwa je w bok. Celuj w ścianę,
  aby dosunąć je do niej równolegle, albo w ostatnie 20 cm krawędzi piętra, by dostawić schody od dołu.
  Alt pozwala dowolnie przesuwać i obracać schody. Na ziemi stoją pod celownikiem.
  Celowanie w element wybiera jego punkty łączenia, Alt pozwala budować swobodnie. Poligon przelicza układy
  z siatek 2 i 3 m względem artefaktu. Górne i dolne zastrzały są lustrzane, sznur okala wszystkie
  cztery strony słupa, a dwa nitowane zawiasy łączą skrzydło drzwi z ościeżnicą.
  Każde skrzydło bramy ma dwa nitowane zawiasy na osi mocowanej do nadproża.
- **Drewno (14.12.2026).** Wybrany styl [A · Leśna osada](art/concepts/timber/pine.jpg) jest wzorem dla większości
  drewnianych budowli. Jasne deski mają różną szerokość, ścięte krawędzie, słoje i sęki. Ciemniejsze słupy i ukośne
  podpory łączą drewniane kołki i jasne wiązania. Ten zestaw obejmuje ścianę pełną, strzelnicę, drzwi, dwuskrzydłową
  bramę, podłogę i schody. Strzelnica ma otwór o szerokości 56 cm.
- **Drewniana warownia.** W menu młotka od początku dostępne są też blanki (18 drewna), dach płaski (9),
  skośny (10), wieżowy (16), drabina (6) i słup z podporami (9). Na murze ułóż płaski dach jako chodnik,
  na jego zewnętrznej krawędzi postaw blanki, a wystające naroża podeprzyj słupami. Narożne baszty
  podnieś o piętro i nakryj każdą dachem wieżowym na jedno pole. Dwie połacie skośne obrócone względem
  siebie o 180° tworzą dach dwuspadowy. Każda wznosi się o pół piętra.
  Ściana trójkątna (6 drewna) dopasowuje się do wskazanego boku połaci. Półściana (12 drewna, 1,375 m)
  zamyka środek pod dachem wieżowym. Celuj w jego dolną krawędź. Połacie mają ciemne wiatrownice
  i belkę przy kalenicy. Dolna krawędź połaci jest wysunięta o 36 cm w poziomie, tworząc okap.
  Dach wieżowy ma ośmiokątne zwieńczenie z mosiężnymi obręczami.
  Drabinę celuj w ścianę lub krawędź górnego podestu. Zostaw nad nią wolne miejsce.
  Idź w stronę szczebli, żeby wejść. Cofaj się przy drabinie, żeby zejść.
  - Gotowe modele są w [models/timber](models/timber). Podgląd pod młotkiem i postawiony element używają tych samych
    siatek. Każda sztywna część ma jedną powierzchnię ze wspólnym materiałem `pine.tres`. Skrzydła obracają się osobno.
    Po zmianach w generatorze lub wymiarach modułów odtwórz modele poleceniem
    `godot --headless --path . res://tools/art/timber.tscn`.
  - W archiwum są też [proste modele do oceny skali](art/concepts/timber/scale.jpg)
    i pozostałe koncepcje [B · Warownia](art/concepts/timber/fortress.jpg) oraz [C · Runiczna cytadela](art/concepts/timber/runes.jpg).
- **Start od zera (14.12.2026).** Zaczynasz z pustymi rękami i bez żadnej umiejętności: klawisze Q, R, F są puste. Wszystko
  zdobywasz. Pierwszy punkt maestrii (poziom 2) uczy pierwszego węzła wybranej podklasy i razem z nim umiejętności klasy
  (Szarża, Wielostrzał, Lodowa nova). Dzięki temu pierwsza noc to sama broń i budowle, a umiejętności są nagrodą.
- **Gałązki, zioła i włókno (15.12.2026).** Rozwidlone patyki z jasnymi przełamami leżą zgodnie z nachyleniem gruntu.
  Zioła mają niebieskie kwiaty i szerokie liście, a krzewy włókna wysokie łodygi z jasnymi kępkami.
  Każdy rodzaj ma sześć współdzielonych modeli. Rozmieszczenie, zbieranie klawiszem E i plony pozostają bez zmian.
- **Skały i złoża (15.12.2026).** W dolinie występują spękane, miejscami omszałe głazy i jasne odłamki.
  Żelazo rozpoznasz po rdzawych żyłach i bryłkach rudy, a kryształ klątwy po świecących fioletowych szpicach.
  Każdy rodzaj skały, w tym klify na obrzeżach, ma sześć współdzielonych wariantów. Drobne detale znikają
  z daleka. Kolizje i znaki wydobycia korzystają z tych samych ścian skalnych. Układ zasobów pozostaje bez zmian.
- **Sierść zwierząt.** Jelenie i dziki mają płynne cieniowanie i łagodne przejścia barw na tułowiu,
  szyi, głowie i nogach. Poroże i szczecina zachowują wyrazistą sylwetkę przy oddalaniu kamery.
- **Jelenie i dziki (16.12.2026).** Jelenie pasą się parami na obrzeżach lasu, a dziki ryją w ziemi
  bliżej drzew. Pierwszej pary dzików szukaj w jednym z najbliższych zagajników. Gdy dzik podniesie łeb,
  masz chwilę na dobiegnięcie do niego i cios zwykłym mieczem. Łucznik i mag mogą polować z dystansu.
  Podejdź do łupu, by zebrać surową skórę (2 z dzika, 3 z jelenia). Przy pełnym plecaku łup zostaje na ziemi.
  W dolinie żyje 12 par zwierząt. Po polowaniu nie pojawiają się ponownie. Poza zasięgiem 100 m od wszystkich graczy zwierzęta pozostają w spoczynku.
  Host rozstrzyga trafienia i przyznaje łup. Polowanie nie daje maestrii i nie wpływa na licznik najazdu.
  Surową skórę można przetwarzać na skórę do produkcji wyposażenia.
- **Drewno i żywica (16.12.2026).** Każde ścięte drzewo nadal daje 16 sztuk drewna. Rozłożysty dąb ze
  złotozieloną koroną daje dodatkowo 4 sztuki twardego drewna. Sosna i świerk z bursztynowymi smugami na
  korze dają po 2 sztuki żywicy. Wierzba daje samo drewno.
- **Stary las (15.12.2026).** W zagajnikach rosną świerki, krzywe sosny, rozłożyste dęby i wierzby o zwisających pędach.
  Każdy gatunek ma dwa warianty. Spękania kory biegną przez rozwidlenia pnia aż na grubsze konary.
  Drzewa współdzielą osiem siatek i jeden materiał.
  Test kolizji, położenia znaku X, upadku i ręcznego przywracania na poligonie uruchamia `godot --headless --path . --fixed-fps 60 res://tests/forest.tscn`.
- **Ścinanie i wydobycie.** Przy pełnej kondycji i trafianiu w słabe punkty kamiennym narzędziem
  drzewo wymaga 17 ciosów (ok. 10–11 s), skała 18 (ok. 11–12 s), a żelazo 23 (ok. 16 s z regeneracją).
  Zielone narzędzia żelazne nadal wykonują o 25% więcej pracy na uderzenie. Drzewo daje
  16 drewna, skała 13 kamienia, żyła 8 rudy (jak w Valheim: wysiłek, potem duży stos). Po pierwszym ciosie na korze
  pojawia się świecący znak X, a na skale świecąca żyła, zawsze po stronie gracza (±57°). Cios w znak liczy się za trzy
  (`ResNode.weak_dmg`) i przenosi znak w inne miejsce, pudło to zwykły cios, a znak zostaje. Kto trafia w znaki,
  ścina drzewo w 17 ciosów zamiast 49. Trafienie sprawdza serwer po punkcie uderzenia (łuk po obwodzie i wysokość,
  `ResNode.on_weak`), znak i wytrzymałość rozsyła wszystkim graczom. Przy celowaniu z narzędziem w torbie nie ma żadnego
  napisu (tylko bez siekiery/kilofa podpowiedź „wytwórz [Tab]”); trafienie w znak sypie złotymi iskrami i brzmi wyżej.
- **Poszycie starego lasu (16.12.2026).** Wokół drzew i skał rosną nieregularne kępy traw, paprocie,
  niskie krzewy, grzyby i mech. Pod koronami leżą liście i drobne, ciemne gałązki. Wiatr lekko porusza
  źdźbłami i liśćmi. Polana startowa i miejsca przy przedmiotach do zebrania pozostają wolne.
  Dekoracje nie mają kolizji. Znikają pod konstrukcjami przy ziemi i wracają po rozbiórce.
  Osiem rodzajów poszycia współdzieli siatki w sektorach MultiMesh o boku 48 m. Kępy stopniowo zanikają między 62 a 80 m.
- **Leśne podłoże F+C (14.12.2026).** Przygaszoną trawę, mech i ziemię łączą nieregularne przejścia.
  Pod drzewami przeważa mech. Skały, fundamenty i wejścia odsłaniają ziemię. Po rozbiórce znikają tylko ślady
  usuniętych elementów. Pod uniesionymi krawędziami podłóg widać wąski nasyp. Kolizje zapewniają grunt i podłoga.
  Plac 36 × 36 m pozostaje płaski. Poza nim grunt wznosi się do 22 cm, w tym do 3 cm drobnych nierówności.
  Surowce zachowują pozycje X/Z i trafiają na wysokość trójkątów kolizji.
  Test ruchu, podparcia i rozmieszczenia surowców uruchamia `godot --headless --fixed-fps 60 res://tests/terrain.tscn`.
  Pięć stałych ujęć, świt i próbki płynnego oddalania kamery na mapie 452 zapisuje `godot --resolution 1600x900 --disable-vsync res://tests/terrain.tscn -- <folder>`.
- **Widok po horyzont.** Kamera sięga na 954 m, za skalny mur po przeciwnej stronie doliny.
  W dzień mgła stopniowo rozjaśnia odległe plany. Noc i magiczna mgła zachowują własny zasięg.
  Między 114 a 174 m pełne drzewa płynnie przechodzą w lekkie sylwetki bez cieni, oparte na położeniu
  konarów i koron każdego wariantu. Po ścięciu znika także sylwetka. Duże skały widać do 230 m.
- **Dolina startowa 640 × 640 m.** Pierwszy obszar zajmuje 40,96 ha. Wokół startu jest płaski plac,
  a poza pierwotnym obszarem 15 polan pod twierdzę. Na mapie rośnie 1950 drzew w 130 zagajnikach
  i na łąkach. W 165 skupiskach leży 660 głazów. Na obrzeżach lasów i w kępach rośnie 500 krzewów włókna i 270 ziół.
  Pod drzewami i skałami można zebrać 338 gałązek i 264 kamyki. W centralnym kwadracie 160 × 160 m
  leży 68 gałązek i 54 kamyki. Cztery komplety startowych narzędzi kosztują razem 56 drewna i 48 kamieni.
  Na nowej mapie 90 złóż żelaza znajduje się co najmniej 80 m od startu, a 36 złóż kryształu od 160 m.
  Dają 720 rudy na 360 sztabek po dostarczeniu węgla oraz 288 kryształów. Zasoby są wspólne dla 1–4 graczy
  i wyczerpują się na stałe. Ręczne odnowienie pozostaje dostępne na poligonie.
  Każdy kolejny pas szerokości 80 m ma własne ziarno i dopisuje identyfikatory po poprzednich.
  Wznowione starsze partie zachowują pierwotne złoża w centrum. Test terenu sprawdza zgodność ich układu.
  Każda rzecz ma swój promień miejsca (`World.ROOM`), więc
  gałązka może leżeć pod drzewem, ale dwa drzewa nie wrosną w siebie. Poligon (Przedmioty → Rozkład surowców) przenosi
  do najbliższego lasu, skałki, żyły żelaza i kryształów, a sandbox sprawdza, że gałązki leżą pod drzewami, kamyki pod
  skałami, drzewa w lasach, a krzewy na ich skraju.
- **Trzy klasy.** Wojownik jest łatwy, łucznik musi robić strzały, mag robi mikstury many.
- **Odblokowania zamiast procentów.** Każde odblokowanie to nowa umiejętność, budowla, przedmiot albo mechanika.
- **Drzewko progresji.** Wspólne dla konta, kupowane za popiół dusz. Gałęzie: Twierdza, Rzemiosło, Klątwa.
- **Maestrie.** Mają osobny ekran: wybierasz klasę, a w jej drzewku jedną z dwóch podklas. Każdy poziom maestrii po pierwszym
  daje punkt, a poziomów jest sześć, więc jedną drogę da się ukończyć w całości. Druga droga jest wtedy zamknięta.
  Między podejściami możesz za darmo zacząć od nowa.
- **Ekran startu.** Czyta się go od góry do dołu: klasa, podklasa, umiejętności, start. Podklasę zmieniasz jednym kliknięciem
  i za darmo, a każda pamięta swój układ punktów. Umiejętności zamieniasz miejscami, klikając dwie po kolei. Opis pokazuje się
  po najechaniu. Bez punktów maestrii żadna podklasa nie jest wybrana, obie można tylko obejrzeć. Cztery paski
  (życie, obrażenia, zasięg, szybkość) porównują klasy. Drużyna i start są w osobnej kolumnie po prawej. Drzewko progresji i pełne maestrie otworzysz w zakładce Progresja.
- **Plan: 8–12 klas na wyjście gry.** Ekran startu i maestrie czytają listę klas z danych i mieszczą 12 bez przewijania,
  więc nowa klasa nie wymaga przebudowy ekranów. Sprawdza to test na 12 klasach.
- **Modele klas i scena na ekranie startu.** Kierunek artystyczny od 13.12.2026: **gładkie, stylizowane modele** w duchu
  prostych figurek low-poly (szata, okrągły hełm z rondem, zaokrąglone naramienniki), tylko bez kanciastych brył. Modele
  nie mają własnej broni: wszystko, co postać trzyma, jest przedmiotem w dłoni (`ToolProps`), bo broń i narzędzia się
  wytwarza. Dłonie są **rękawicami z kciukiem i resztą palców złączoną w jedno** i naprawdę chwytają każdy przedmiot,
  także w widoku z pierwszej osoby. Każdy model jest złożony z części pod skórki.
  - **Wojownik** (`models/warrior/warrior.glb`, ok. 43 tys. trójkątów) powstaje w całości ze skryptu
    `tools/art/stylized_warrior.py` (Blender: `blender -b --factory-startup -P tools/art/stylized_warrior.py -- <plik.glb>
    [folder na podglądy]`). Skrypt buduje bryły z gładkich przekrojów (głowa, broda, wąsy, hełm z grzbietem, szata z
    lamówką, kolczy kołnierz i rękawy, pas z klamrą, naramienniki, karwasze, spodnie, buty), wygładza je
    (podział powierzchni, 1 poziom), daje wagi kości i zakłada szkielet ze starego riga Tripo (`art/warrior_src/rigged.glb`,
    z kośćmi palców), więc animacje idzie, biegnie, blokuje, tnie, leży i pokaz zostają te same. Bez miecza i
    tarczy na plecach.
  - **Stanie (13.12.2026).** Stanie z Tripo to postawa do walki (szeroki rozkrok, broń przed sobą). W grze wojownik
    **stoi spokojnie**: ręce opuszczone wzdłuż ciała, łokcie lekko zgięte, stopy pod biodrami, powolny oddech i lekkie
    kołysanie. Ten klip (`idle`) skrypt robi sam (`make_idle`, ramiona opuszczone o `IDLE_ARM_DROP` = 78° z pozy T).
    Postawa do walki zostaje jako `ready` i jest tylko na ekranie startu: po pokazie klasa zostaje w gotowości
    (`ClassBody.stance`). Sandbox sprawdza, że w spokojnym staniu dłoń jest poniżej 1,05 m (jest 0,99, w gotowości
    1,24), a stopy są bliżej siebie niż w gotowości (0,34 m wobec 0,92).
  - **Poprawki ciała (13.12.2026):**
    - **Ramiona połączone z tułowiem.** Rig stoi w pozie T, a ręce w grze wiszą. Naramienniki szły więc za ramieniem
      i przy opuszczonej ręce odjeżdżały w bok jak osobne kule; potem, rozdzielone między obojczyk i ramię, wyginały się
      i od tyłu wyglądały dziwnie. Teraz naramiennik (czasza na barku i pod nią trzy płyty **dookoła całego ramienia**, każda
      lekko rozszerzona u dołu i zachodząca na następną) jest
      **zaprojektowany dla ręki opuszczonej** i w tej pozie przypięty do kości (`bind_idle`: każdy punkt przechodzi przez
      odwrotność swojego wygięcia w spokojnym staniu). W grze stoi więc dokładnie tak, jak go narysowano, a w ruchach czasza idzie
      za ramieniem w 45%, a płyty w całości, jak sztywny mankiet (dzielone z obojczykiem skręcały się przy uniesionej
      ręce). Czasza jest płaska, nie jak kula. Od szyi do ramienia biegnie
      kolcza narzuta, więc tułów i rękaw są jednym kawałkiem kolczugi. Przycisk Poligonu „Sprawdź naramienniki”
      (`ModelChecks.pauldron_fit`, `pauldron_wrap`) mierzy, jak daleko środek naramienników jest od barku i czy płyty
      obejmują ramię dookoła (12 wycinków po 30°, 4–14 cm pod barkiem). Sandbox wymaga mniej niż 8 cm w każdym ruchu
      (jest najwyżej 6,4 cm, w gotowości; środek płyt wisi 6 cm pod barkiem) i wszystkich 12 wycinków w staniu,
      gotowości i ciosie. Poprzednie naramienniki miały 8–9.
    - **Szata obejmuje nogi.** Najpierw były to dwie płaskie poły, przód i tył, otwarte po bokach. Każda połowa poły szła
      sztywno za swoim udem, więc w ruchu poły łamały się w kanciaste płyty, a nogi wychodziły bokami. Teraz szata to
      **jedna okrągła spódnica** dookoła nóg, rozszerzająca się ku dołowi, z lamówką na dole. Od pasa do 84 cm idzie z
      miednicą, niżej za udami: każdy punkt dzieli się między uda według cosinusa kąta wokół ciała. Boki idą więc za
      swoją nogą, przód i tył po połowie za obiema, płynnie, bez sztywnych pół i bez rogów. Uda są szczuplejsze.
      Przycisk Poligonu „Sprawdź spodnie pod szatą” (`ModelChecks.skirt_clip`) wygina ciało na procesorze w klatkach
      animacji i liczy punkty spodni, które wychodzą przez szatę. Szata jest próbkowana co 1,5 cm, wokół miednicy w
      komórkach 2 cm × 5°. Pierwszy gładki model: stanie 161, chód 33, blok 95, bieg 121, cios 299. Dwie poły po poprawce:
      stanie i chód 0, blok 12, bieg 107, cios 246. Okrągła szata: stanie i chód 0, blok 26, bieg 70, cios 123,
      gotowość (szeroki rozkrok) 132. Ale pomiar pomijał wszystko powyżej 95 cm, a tam, tuż pod pasem, udo przy boku
      wystawało 5 mm przez szatę. Teraz liczy się wszystko aż do dolnej krawędzi pasa (99,5 cm), bez zaokrąglonego dołu
      tuniki, który siedzi w ciele pod pasem. Szata jest trochę szersza w biodrach i u dołu: stanie i chód 0 (poprzednia
      miała 4 pod pasem), blok 10, bieg 69, cios 114, gotowość 111. Szata nie ma fizyki tkaniny, więc przy dużym kroku noga trochę ją przebija. Sandbox
      wymaga 0 w staniu i chodzie, mniej niż 25 w bloku i mniej niż 200 w najgorszej klatce.
    - **Bez sakiewki.** Sakiewka wisiała z pasa pod szatą i z tyłu wystawała przez materiał. Usunięta; sandbox sprawdza,
      że nic nie wisi z pasa niżej niż 98 cm.
    - **Stopy.** But szedł prosto do przodu, a kości stopy rigu idą o ok. 19° na zewnątrz, więc przy chodzie wyginał się
      dziwnie. Był też zlepkiem dwóch brył. Teraz stopa to jedna bryła od pięty do zaokrąglonego czubka, wzdłuż kości
      stopy, z płaską podeszwą pod spodem, zginająca się w śródstopiu.
    - **Broda** wyrasta z twarzy: najgrubsza na brodzie, cienieje do zera na górnym brzegu i na końcach, gdzie chowa się
      3 mm pod skórę, więc nie ma rantu. Górny brzeg biegnie pod ustami, a po policzkach wznosi się w baki, które
      dochodzą do włosów przed uszami. Wcześniej broda siedziała na twarzy jak kubek z grubym brzegiem.
  - **Dłonie.** Rękawica to dłoń, jedna łapka na cztery palce (kości palca środkowego, serdecznego i małego idą razem z
    wskazującym) i kciuk. Skrypt liczy pozy palców do chwytu: w przekroju przez trzonek szuka kątów trzech stawów
    łapki, które owiną trzonek bez wchodzenia w niego (rękawica może się wcisnąć na 6 mm), a kciuk dobiera siatką kątów
    tak, żeby zamknął się na trzonku nad łapką. Pozy idą do pliku jako jednoklatkowe klipy: `hand_relax`, `hand_fist` i
    `hand_grip_16/24/32` (promień trzonka w mm). W grze `HandGrip` (`scripts/player/hand_grip.gd`, modyfikator
    szkieletu) ustawia palce każdej dłoni osobno, nad animacją: pozę chwytu dla promienia trzonka (między zapisanymi
    pozami płynnie), pięść albo luźną dłoń, z łagodnym przejściem.
  - **Uchwyt.** Na każdej dłoni jest punkt `grip_L` / `grip_R`: oś Y biegnie wzdłuż trzonka (od małego palca do
    kciuka), -Z w stronę knykci. Przedmiot z `ToolProps` (trzonek wzdłuż +Y, głowica do -Z) trafia tam przesunięty o
    promień trzonka w stronę wnętrza dłoni. Promienie: `ToolProps.GRIP` (siekiera i kilof 22 mm, młotek 20, topór bojowy
    24, wielki miecz 22, miecz 17, tarcza 16), a trzonki z brył mają właśnie takie grubości.
  - **Rig Tripo nie jest symetryczny**: prawa dłoń leży ok. 2 cm od odbicia lewej. Dlatego ręce i dłonie skrypt buduje
    każdą osobno na prawdziwych stawach (`jr`), a resztę ciała na stawach uśrednionych lewo-prawo.
  - **Skórki** (`Skins`, `scripts/data/skins.gd`). Każdy materiał modelu to jedna rola koloru: skóra, włosy, oczy,
    stal, kolczuga, szata, lamówka, skóra wyprawiona, rękawice, spodnie, buty, mosiądz. Skórka podaje nowe kolory dla
    wybranych ról i może chować całe części. Części to osobne siatki na tym samym szkielecie: ciało, hełm, tors,
    naramienniki, pas, nogi, buty, ramiona, przedramiona i dłonie. Następny krok to podmiana części na inną siatkę.
    Wojownik ma cztery skórki: Szkarłat (domyślna), Straż północy, Popielna kompania i Bez hełmu.
  - **W grze** inni gracze widzą wojownika jako ten model (`ClassBody`, `scripts/player/class_body.gd`). Animacja wynika z
    ruchu: spokojne stanie, chód albo bieg w tempie kroków, blok, cios, leżenie po powaleniu. W prawej dłoni jest broń albo narzędzie, w
    lewej tarcza albo druga broń; pusta dłoń jest luźna, a przy bloku bez niczego w lewej zaciska się w pięść.
    Klasa bez modelu dostaje bryły, z tymi samymi wywołaniami; dziś mają modele wszystkie trzy.
  - **Pierwsza osoba** (`ViewModel`, `FPHand`): klasa z modelem widzi swoje dłonie z tego samego modelu, w tej samej
    skórce. Z całego modelu widać ramię, przedramię i dłoń, bez cienia.
    - **Ręka wychodzi z ciała (14.12.2026)**, nie z powietrza: dawniej widać było samo przedramię, a przy łuku wisiało ono
      ucięte na środku ekranu. Teraz bark jest przypięty do kamery pod okiem i trochę za nim
      (`ViewModel.SHOULDER`), poza kadrem, a ramię i przedramię sięgają z niego do dłoni (odwrotna kinematyka dwóch kości w
      `FPHand.reach`, łokieć na zewnątrz i w dół, `ViewModel.ELBOW_OUT`). Dłoń zostaje tam, gdzie była, więc chwyt się nie
      zmienia, a ręka wchodzi w kadr od dolnej krawędzi ekranu.
    - **Ręka nie odrywa się od ciała w zamachu (14.12.2026)**: w zamachu i ciosie pięścią dłoń wychodzi dalej, niż
      sięga ramię, i ramię urywało się w powietrzu na środku ekranu (jego koniec było widać). Teraz bark idzie za dłonią,
      najbliżej przypiętego barku, ile sięga ramię, ale zawsze poza kadrem (`FPHand.shoulder_point`, skręca od barku w dół
      i do tyłu). Gdy dłoń jest tak wysoko, że w zasięgu ramienia nie ma miejsca poza kadrem, dłoń z bronią schodzi
      w dół tylko tyle, ile trzeba (`FPHand.pull`). Sandbox sprawdza w każdej klatce zamachu (broń, pięści, siekiera),
      że bark jest poza ekranem; Poligon ma „Zamach w zwolnionym tempie”, a `fp_shots` robi też zdjęcie w połowie
      zamachu (`<klasa>_<rzecz>_swing.png`).
    - **Broń w twoich rękach nie wchodzi w innych ani w ściany**: cały widok z pierwszej osoby jest narysowany w 1/10
      wielkości tuż przed okiem (`ViewModel.SHRINK`; kamera widzi od 5 mm). Obraz jest ten sam, ale bryły są kilka
      centymetrów od oka, więc nic ze świata nie stoi bliżej i nie przecina miecza, nawet gdy ktoś stoi tuż przed tobą.
      Dłonie mają własną warstwę i własną lampę (`ViewModel.LAYER`), bo lampa przy kamerze świeciłaby na tak bliskie
      bryły za mocno.
    - Scena `tests/fp_shots.tscn` robi zdjęcia z pierwszej osoby: każda klasa, każda rzecz w dłoni (broń, siekiera,
      kilof, młotek, pięści), na wprost, w dół, z wojownikiem tuż przed tobą i w połowie zamachu
      (`godot --path . res://tests/fp_shots.tscn -- <folder> [klasy...]`). Dłoń stoi tak, że jej uchwyt pokrywa się z
    trzonkiem trzymanej rzeczy, i zamyka palce na nim. Przedramię jest prostopadłe do trzonka, więc gdy trzonek stał
    pionowo, ręka celowała prosto w kamerę. Dlatego dłoń z przedmiotem jest odchylona (`ViewModel.HAND_TILT`: trzonek
    nad nadgarstek i do środka ekranu): ręka wchodzi z dolnego rogu, z karwaszem i kolczym rękawem. Ostrze obraca się
    na własnym trzonku płazem do kamery, co nie zmienia chwytu. Tarcza stoi płasko przodem do wroga. Gołe ręce to dwie
    pięści. Prawa dłoń łucznika obejmuje uchwyt pod strzałą, lewa podąża za cięciwą. Mag trzyma kostur w prawej.
  - **Walka z pierwszej osoby (15.12.2026)**. Ruch dłoni uwzględnia skręt, krok i zmianę prędkości.
    Przy zmianie slotu stary przedmiot opada, a nowy unosi się w czasie istniejącej przerwy 0,25 s.
    - Miecz co drugie cięcie zmienia kierunek. Ostrze zostawia krótką smugę i przecina środek kadru przy 39% ruchu.
      Po potwierdzeniu trafienia przez hosta animacja zatrzymuje się na 33 ms. Kamera przechyla się wokół osi celowania.
      Tarcza ustępuje przy trafieniu, mocniej po idealnym bloku.
    - W FPP po 2,2 s bez walki postać płynnie opuszcza wyposażenie do bioder. Patrząc
      przed siebie, masz wolny widok. Spójrz w dół, żeby zobaczyć dłonie i trzymane przedmioty.
      Atak, blok i celowanie podnoszą je bez dodatkowego opóźnienia akcji.
    - W spoczynku łucznik niesie opuszczony łuk w prawej dłoni. Celowanie lub rozpoczęcie naciągu
      podnosi łuk i wprowadza lewą dłoń ze strzałą. Po strzale łucznik pozostaje w gotowości przez 2,2 s.
      Pełny naciąg trwa 0,8 s i kosztuje 10 kondycji. Obie części cięciwy spotykają się przy nasadzie strzały.
      Pełny naciąg sygnalizują biały błysk i krótki dwudźwięk. Po strzale lewa dłoń nakłada kolejną strzałę,
      o ile gracz ma jeszcze amunicję. Anulowanie naciągu wycisza dźwięk.
    - Kryształ kostura przyciąga drobiny podczas regeneracji wizualnej po rzucie. Pocisk magii ma chłodną smugę,
      kula ognia bursztynową. Efekt startuje przy krysztale, a host dalej liczy trafienie od poziomu oczu.
    - Potwór ugina tułów w kierunku uderzenia, po chwili reaguje głowa. Impuls jest słabszy u dużych stworzeń.
      Odrzut modelu nie zmienia kolizji ani tempa ataku potwora.
    - Klienci przesyłają naciąg i odrzut tarczy w istniejącym pakiecie ruchu. Pozostali gracze widzą zwolnienie
      cięciwy i rzut czaru przy pojawieniu się pocisku. Test lokalny to `res://tests/combat.tscn`.
      Do testu sieciowego uruchom tę samą scenę w dwóch procesach z argumentami `-- host archer` i `-- client archer`.
      Dostępne są też `warrior` i `mage`. Opcja `capture` w trybie okienkowym zapisuje kadry do `build/combat/`.
  - **Pięść**: kciuk nie jest szukany jak przy trzonku (tam szukanie dawało kciuk sterczący na bok albo różny w każdej
    dłoni). Skrypt kieruje go prosto na przód środkowego członu złożonej łapki i zgina o `FIST_THUMB_CURL` (65°), tak
    samo w obu dłoniach. Z pierwszej osoby, od tyłu, kciuk pięści nadal trochę wygląda jak wskazujący palec; to do
    poprawy.
  - **Ekran startu** ma scenę 3D (`ShowStage`) między siatką klas a podklasami. Wybrana klasa wchodzi na oświetlone podium,
    robi pokaz i zostaje w gotowości do walki z bronią w rękach (animacja `ready`; w grze ta sama postać stoi spokojnie). Tylne światło ma kolor klasy, a postać można obracać myszą.
  - **Poligon, zakładka Podgląd**: manekin twojej klasy przed tobą, z przyciskami do każdej animacji, do chowania broni,
    do obracania o 90°, do każdej skórki (także na twoich dłoniach z pierwszej osoby) i do broni w obu rękach.
    Animacje: stoi (spokojnie, jak w grze), gotowość (ekran startu), idzie, biegnie, blok, cios, powalony, pokaz.
    - „Sprawdź symetrię” mówi, jaka część ciała ma odbicie po drugiej stronie, bez rąk i z rękami. Liczy na punktach
      rozsianych po powierzchni trójkątów co najwyżej co 8 mm, w komórkach co ok. 1 cm. Na samych wierzchołkach gładki
      model z dużymi trójkątami wychodził niesymetryczny tylko dlatego, że wierzchołki leżą rzadko.
    - „Sprawdź chwyt dłoni” podaje, co trzyma każda dłoń, jak mocno zgięte są palce (luźna dłoń ok. 16°, chwyt 55–70°) i
      jak daleko trzonek jest od kości dłoni.
    - „Sprawdź rozciąganie przy biodrach” wygina manekina w stanie, chodzie, ciosie i bloku. Liczy pozycje wierzchołków
      na procesorze (te same wagi i kości co karta graficzna) i podaje, jaka część krawędzi między 20% a 45% wysokości
      rozciąga się ponad 1,6 raza albo zgniata poniżej 0,4. Sandbox wymaga mniej niż 9%; nowy wojownik ma ok. 1%.
    Scena `tests/model_shots.tscn` robi zdjęcia modelu klasy w świecie gry, ze światłem gry, w wybranych klatkach każdej
    animacji, z przodu, z boków, od tyłu i z bliska na biodra, barki (z przodu i z tyłu), głowę i stopy
    (`godot --path . res://tests/model_shots.tscn -- <folder> [klasa] [klatki] [widoki]`; np. `"attack:0.15,0.25;show:0.25"
    "front,br,shoulder"` robi tylko te klatki i te widoki). Sama szuka miejsca, gdzie w promieniu 4 m nic
    nie stoi (drzewa i skały zasłaniały model), z dala od artefaktu, którego fioletowe światło barwiło szatę na zrzutach.
  - **Łucznik i mag (13.12.2026)** w tym samym stylu co wojownik: gładkie bryły w płaskich kolorach na tym samym rigu,
    dłonie-rękawice, części pod skórki. Budują je `tools/art/stylized_archer.py` i `tools/art/stylized_mage.py`
    (`blender -b --factory-startup -P tools/art/stylized_mage.py -- <plik.glb> [folder na podglądy]`), a wspólna część
    (rig, kształty, wagi, dłonie, pozy palców, uchwyty, animacje, eksport) jest w bibliotece `tools/art/stylized.py`.
    Wojownik ma jeszcze własną kopię tych części w swoim skrypcie.
    - **Mag** (`models/mage/mage.glb`, ok. 50 tys. trójkątów): długa niebieska szata do łydek z ciemną lamówką i pasem
      przez środek, szerokie rękawy od łokcia z mankietem, pelerynka na ramionach z mosiężną zapinką, wysoki kołnierz,
      szarfa, spiczasty kapelusz z szerokim rondem i czubkiem odgiętym do tyłu, siwa szpiczasta broda z wąsami, gołe
      dłonie. Szata niżej idzie częściowo za łydkami, żeby nogi nie przebijały jej w chodzie.
    - **Łucznik** (`models/archer/archer.glb`, ok. 57 tys. trójkątów): zielony kaptur z jednej skorupy (otwór na twarz
      zwęża się nad czołem w szew, z tyłu zwisający szpic), kołnierz-pelerynka z wyciętym brzegiem, tunika do pół uda,
      skórzany pas z klamrą i pas przez pierś, kołczan na plecach z wylotem nad prawym barkiem i pięcioma strzałami
      z lotkami, rękawy do łokcia, karwasze (na lewej, łuczniczej ręce długi, prawie do łokcia), wysokie buty.
      Kołczan to osobna część `quiver`; z założenia jest po jednej stronie, więc sprawdzanie symetrii go pomija
      (`Devtools.ONE_SIDED`).
    - **Broń trzymana po swojemu.** Pozy rąk liczy odwrotna kinematyka (`arm_to`): podaje się, gdzie ma być środek
      trzonka i w którą stronę ma iść trzonek, a skrypt ustawia ramię, łokieć, obrót przedramienia i zgięcie
      nadgarstka (do 40°). W spoczynku mag trzyma kostur pionowo przy prawym boku, a łucznik łuk pionowo przy prawym
      (sandbox sprawdza, że trzonek stoi pionowo). Ta sama ręka trzyma broń tak samo w chodzie i biegu, druga
      macha jak u wojownika.
    - **Własne animacje** zamiast cięcia mieczem: mag bierze zamach i pcha głowicę kostura w przód (cios przy czarze),
      na ekranie startu unosi kostur wysoko i wbija go przed sobą, a w gotowości trzyma go skośnie z lewą dłonią
      uniesioną. Łucznik obraca się bokiem, wyciąga łuk, zakłada strzałę, naciąga do brody i puszcza; na ekranie
      startu robi pełne naciągnięcie, a w gotowości trzyma łuk nisko ze strzałą na cięciwie. Chód, bieg, blok i leżenie
      są z rigu, jak u wojownika.
    - **Łuk i kostur** powstają w `ToolProps`. Zewnętrzny model łucznika korzysta z lustrzanego odbicia animacji
      z pliku GLB. Kość oznaczona w pliku jako lewa trzyma łuk po prawej stronie postaci.
    - **Skórki**: łucznik Leśny, Jesień, Cień, Bez kaptura; mag Błękit, Żar, Nocny, Bez kapelusza. Doszła rola koloru
      lotki (`feather`). Pelerynki są przypięte w spokojnym staniu z obiema rękami w dół, więc ich kształt zostaje
      symetryczny.
    - **Poligon**: przycisk „Wszystkie klasy obok siebie” stawia trzy modele w rzędzie przed tobą, każdy z pierwszą
      bronią, do porównania (znikają z manekinem).
    - **Poprawki łucznika i maga (14.12.2026)**:
      - Łucznik bez kaptura miał łysinę: włosy były tylko pasem dookoła głowy. Teraz czubek głowy przykrywa czapka włosów
        (`stylized.crown`).
      - Kaptur miał z góry dziurę, a nad czołem szczelinę. Teraz jest jedną zamkniętą skorupą (z zewnątrz i od środka)
        z otworem tylko na twarz: gdzie otworu nie ma, oba brzegi materiału to te same wierzchołki, więc nad czołem jest
        zszyty. Wcześniej był ‚C’, którego końce tylko się stykały z przodu, a wygładzanie rozsuwało je w szczelinę, przez
        którą prześwitywało. Od otworu na twarz przez czubek do szpica z tyłu biegnie szew, lekko nad materiałem.
      - Szaty przy barkach wchodziły w ramiona. Bark i rękaw do łokcia są teraz rysowane dla ręki opuszczonej w spokojnym
        staniu i do niej przypięte (`stylized.hanging_sleeve`, jak naramienniki wojownika). Wcześniej ramię w T-pozie
        wyginało materiał w dół. Pelerynka maga i kołnierz łucznika są szersze na bokach (przykrywają górę ramion), a
        pelerynka jest głębsza z tyłu, bo barki rigu stoją 6–7 cm za środkiem ciała.
      - Paski sięgają do końca. Ciemny pas maga nad guzikiem zaczyna się w szarfie i stoi 3 mm nad szatą, bo w pasie
        szata się wybrzusza i pas w niej znikał. Pas łucznika przez pierś schodzi pod pas biodrowy i z tyłu wchodzi w
        kołczan.
      - Mag: dłoń wychodziła z szerokiego, pustego mankietu na cienkim nadgarstku i wyglądała, jakby wisiała w
        powietrzu. Teraz przedramię jest pełne i przechodzi w dłoń, rękaw rozszerza się mniej (mankiet 8 cm zamiast 9,4), a
        w środku ma ciemną podszewkę, więc wnętrze nie świeci jak pusty pierścień.
      - Ręce wchodziły w tułów. Łucznik w gotowości (ekran startowy) trzymał łuk i cięciwę tak daleko przed sobą, że
        wyprostowana prawa ręka szła z barku, cofniętego przez obrót ciała, prosto przez pierś. Teraz łuk jest bliżej,
        ciało mniej obrócone i łokieć wychodzi w bok. Strzałę nakłada z ciałem tylko lekko obróconym i łukiem niżej, a
        bokiem staje dopiero przy naciąganiu (tak jak prawdziwy łucznik). Mag w gotowości i w ciosie trzyma otwartą lewą
        dłoń trochę dalej w bok, bo przyciskał ramię do boku.
      Sandbox sprawdza, że kaptur i kapelusz są zamknięte na czubku (`ModelChecks.top_gap`), że włosy łucznika sięgają
      wyżej niż czubek głowy i że kaptur nic nie przepuszcza: promienie ze środka głowy przez czoło i przód kaptura
      muszą trafić w materiał, a na wysokości oczu wyjść przez otwór na twarz (`ModelChecks.rays_through`; stary kaptur
      przepuszczał środkowy promień). Sprawdza też ręce w tułowiu (`ModelChecks.arm_clip`): ile centymetrów ramienia i
      przedramienia (bez barku, który zaczyna się w ciele przy obojczyku) jest pod tuniką lub pasem, w 10 chwilach
      każdej animacji. Najwyżej 40; stojąc ręce opierają się o boki na ok. 25, łucznik w gotowości miał ok. 270, przy
      nakładaniu strzały ok. 200, a mag ok. 45. Na Poligonie liczy to przycisk „Sprawdź ręce w tułowiu”.
  - **Broń nie wchodzi w swoją postać (14.12.2026)**, niezależnie od animacji i od rzeczy w dłoni. Robi to `PropGuard`,
    modyfikator szkieletu działający po animacji i palcach:
    - Ciało to kawałki wzdłuż kości: biodra, pierś, głowa, uda, łydki, stopy, ramiona i przedramiona. Każdy kawałek ma
      zmierzony z siatki zarys (raz na model): jak gruby jest strój na 4 wysokościach i w 12 kierunkach dookoła kości.
      Dzięki temu pierś jest szersza niż głębsza, szata rozkloszowana, a kołczan wystaje z tyłu.
    - Co klatkę rzecz w dłoni (punkty z jej powierzchni, część w pięści pominięta) sprawdzana jest z tymi zarysami.
    - Gdy rzecz wchodzi w ciało, najpierw obraca się nadgarstek (najwyżej 85°). Każdy kawałek pcha rzecz w jedną stronę,
      ku stronie dłoni. Pchanie każdego punktu osobno się znosiło, gdy kostur szedł przez środek nogi.
    - Czego obrót nie usunie (tarcza przy twarzy w bloku), to ręka odsuwa: ramię i łokieć sięgają dalej, najwyżej 25 cm.
    - Gdy nic nie przeszkadza, obrót i odsunięcie powoli puszczają.
    W praktyce tarcza w spokojnym staniu wisi bokiem przy nodze, a nie przed udem. Miecz odchyla się od uda. Kostur w
    ciosie nie przechodzi przez szatę, a łuk nie leży w przedramieniu. Koszt to ok. 0,5–0,8 ms na postać na klatkę.
    Przycisk Poligonu „Sprawdź broń w ciele” i sandbox (`ModelChecks.prop_clip`) wyginają manekina na procesorze w
    klatkach chodu, biegu, ciosu, bloku i pokazu, z rękami ustawionymi przez `PropGuard`. Liczą centymetrowe komórki
    rzeczy w dłoni, które leżą za powierzchnią ciała. Przed zmianą było ich do ok. 800, teraz najwyżej kilka, przy
    trzonku obok własnego nadgarstka; dotyczy to broni i kilofa we wszystkich trzech klasach.
  - **Historia: wojownik z Tripo (do 13.12.2026).** Poniższe punkty opisują poprzedni model, „mroczny realizm” z Tripo:
    pełna siatka z teksturami, z własnym mieczem i tarczą. Zostają jako zapis prób; skrypty `tools/art/model_*.py` i
    `tools/art/classes/*.json` nadal działają dla modeli z Tripo.
  - **Poprawki modelu wojownika (12.12.2026)**: zniknął „nóż” wbity w biodro (rękojeść, jelec i głowica miecza z pochwy
    zostały na ciele po wycięciu broni), miecz w dłoni nie jest już odwrócony i połamany, a ciało nie ma dziur.
    Rozdarcia w tabardzie na wylot też są zamknięte. Zostają tylko wąskie szczeliny między warstwami poł, jak w prawdziwym
    ubraniu.
  - **Symetryczna zbroja wojownika (12.12.2026)**: Tripo kształtuje każdą stronę osobno, więc model miał płytę na jednej
    łydce, różne buty i różne połówki napierśnika. Teraz prawa połowa ciała jest lustrzanym odbiciem lewej: nagolenniki,
    buty, naramienniki, taszki i pierś są takie same po obu stronach. Tekstura też jest odbita, więc na środku piersi
    widać lustrzany wzór.
    Poły tabardu, które trzymały obie nogi naraz, rozciągały się między nogami jak pajęczyna. Teraz wiszą z bioder.
    Na pasku i nad płytą uda zostawały płaskie łaty w kształcie gwiazdy, z kolcami, po pasku, pod którym przechodził
    miecz. Teraz pasek jest skórzany na całej długości, a łata jest gładka.
    Przy szerokim rozkroku w wycięciu tylnej poły wisiała podszewka: płaska, rozmazana płachta od krocza do ziemi.
    Podszewka jest wycięta, tylna poła jest cała, a dziury na wylot (oczka z tyłu tabardu i dwie mniejsze) są zamknięte.
    Kolejna runda poprawek po zrzutach z gry:
    - stopy stoją na ziemi we wszystkich animacjach (w spoczynku zapadały się do 7 cm pod ziemię);
    - tylna poła i boczne skóry wiszą z bioder jak spódnica, zamiast rozjeżdżać się na boki przy rozkroku;
    - z dolnego brzegu tabardu zniknęły latające okruchy;
    - oczko w skórzanej klapie na udzie jest zamknięte (patrząc pod kątem, było przez nie widać udo);
    - pachy marszczą się mniej;
    - tekstura ciała jest wypalona na nowo, bez plam i płaskich łat po decymacji.
    Następna runda (zrzuty i film z gry):
    - dwa długie płaty na tylnych rogach szaty są usunięte, a tylna poła, przedni tabard i boczne skóry pod płytami
      biodrowymi kończą się prostym brzegiem zamiast postrzępionych ząbków;
    - nogi nie gniotą się w wypadzie: płyty uda i kolana idą każda za swoją kością, a przy kolanie nie wystrzeliwują już
      kolce (wcześniej część płyt kolana była przypisana do miednicy i zostawała w miejscu, gdy udo szło w górę);
    - biała kropka na nodze ze zrzutów to celownik na środku ekranu, a nie dziura: siatka ma 0 otwartych krawędzi.
    Runda naprawcza (13.12.2026), po zrzutach z brązową nogą:
    - nogi znów są stalowe jak reszta zbroi. Pudełka przycinania z poprzedniej rundy sięgały w nogi: odcięły tył łydek,
      tył ud pod tylną połą i zewnętrzną stronę kolan, a dziury zostały załatane płaskim brązem. Teraz przycinanie usuwa
      tylko kawałek połączony ze wskazanym punktem, więc noga, która przechodzi przez to samo pudełko, zostaje cała;
    - szata ma znów swoje postrzępione końce jak w oryginale z Tripo: tylna poła, przedni tabard i skórzane płaty pod
      płytami biodrowymi nie są już ścięte na płasko. Usunięte są tylko dwa długie paski na tylnych rogach szaty (przednie
      brzegi tylnej poły, które zwisały za udami prawie do kolan) i okruchy pod nimi;
    - krocze: przedni tabard nie rozjeżdża się w odwrócone „V” przy rozkroku. Wyostrzanie wag dzieliło jego dolną część
      między dwa uda; teraz wyostrzane są tylko kości samej nogi względem siebie, a udział miednicy zostaje, więc tabard
      wisi z bioder, a góra wewnętrznej strony ud nie łamie się w odłamki;
    - więcej szczegółu: ciało ma 40 tys. trójkątów zamiast 20 tys., więc krople i rozdarcia tabardu wyglądają jak
      w oryginale, a nie jak gwiaździste łaty;
    - lewa i prawa strona są takie same także po uproszczeniu siatki (decymacja lustrzana względem środka), a skórzany
      płat na udzie nie ma już guza z ząbkiem sterczącym w bok: szczelina między ząbkami, przez którą widać nogę, nie jest
      łatana jak dziura.
    Runda jakości (13.12.2026), po zrzutach „wygląda jak w 144p”:
    - ostre tekstury: ciało nie jest już upraszczane ani wypalane na nowo, tylko zostaje pełną siatką Tripo (54 tys.
      trójkątów) z jej własnymi teksturami i układem UV. Wypalanie przepisywało wszystko na jeden atlas 2048 px, więc
      każdy fragment zbroi dostawał mniej pikseli niż w oryginale i całość była rozmyta. Teraz nogi mają 2048 px, a tors
      1024 px, jak w Tripo;
    - stal wygląda jak stal: segmenty Tripo mają tylko teksturę koloru, więc całość była matowa jak glina (metaliczność 0,
      szorstkość 0,9). Każda tekstura koloru dostaje teraz mapę metaliczności i szorstkości liczoną z samego koloru:
      szare, mało nasycone miejsca są stalą (metaliczną, gładszą, szorstszą tam, gdzie ciemniej albo rdza), a brązy
      i czerwienie to skóra, materiał i futro (matowe). Maska jest rozmyta na ok. 1/170 tekstury, żeby płyta była
      metalowa w całości, a nie w plamy jak moro;
    - tylna poła szaty nie wygina się w dziwne fałdy i brzuchy: leżała w paśmie, w którym waga uda przechodzi w wagę
      miednicy (16–19 cm od kości), więc każdy jej wierzchołek miał inną mieszankę i płachta się łamała. Teraz materiał za
      nogami wisi jak spódnica: u góry z miednicy, a ku dołowi coraz mocniej za udem po swojej stronie (do 40% przy
      brzegu), z płynnym przejściem przez środek. Wagi są wygładzone wzdłuż materiału;
    - fioletowe smugi na biodrze ze zrzutów to światło artefaktu, przy którym stał wojownik, a nie błąd modelu.
    - próba, która nie weszła: taszki (płyty na bokach ud) wieszane od pasa jak spódnica. Przy wypadzie otwierały
      jasne dziury w podszewce, więc nadal idą sztywno za udem.
  - **Jak powstaje model** (wspólne skrypty dla wszystkich klas):
    Każda klasa ma plik ustawień `tools/art/classes/<klasa>.json` (wzór: `warrior.json`). Są w nim:
    - folder roboczy i plik segmentów z Tripo;
    - wysokość postaci i wysokość pasa (dziury powyżej pasa są zamierzone, jak szczeliny przyłbicy);
    - które segmenty są osobnymi rzeczami (tarcza);
    - broń robiona osobnym modelem i jej długość;
    - co wyciąć z ciała (miecz u pasa: oś i promienie);
    - którą połowę odbić;
    - jaką podszewkę usunąć;
    - co odciąć (`trim`: prostopadłościan i punkty na kawałku do odcięcia, np. luźne paski szaty);
    - budżety trójkątów;
    - klipy animacji;
    - co postać trzyma w rękach i jak (`blade`: ostrze w pięści, z kątami chwytu; `arm_shield`: tarcza na przedramieniu).
    Nowa klasa to nowy plik ustawień. Kod piszemy tylko wtedy, gdy klasa trzyma coś nowego (łuk, kostur), jako nowy
    rodzaj chwytu w `model_assemble.py`.
    1. Tripo: model z opisu, potem `segment_model`. Broń do ręki robimy osobnym modelem Tripo (`art/warrior_src/sword_src.glb`):
       miecz wycięty z segmentów był rozsypanym zbiorem trójkątów.
    2. `tools/art/model_prep.py -- tools/art/classes/<klasa>.json` (Blender), zapisuje `<folder>/prep/`:
       - skala do wysokości klasy i zespawanie części w jedną zamkniętą siatkę (części Tripo stykają się co do setnej milimetra, a osobna
         decymacja otwierała szwy, stąd dziury z tyłu);
       - wycięcie miecza wiszącego u pasa wzdłuż jego osi, razem z jelcem, ale tylko po zewnętrznej stronie, żeby nie ruszyć zbroi;
       - odbicie lewej połowy na prawą (`bmesh.ops.symmetrize`). Płaszczyznę symetrii dopasowujemy do górnej części ciała
         w pozie T, bo Tripo przesuwa model o ok. 1,5 cm w bok. Odbijamy stronę z mieczem u pasa, dlatego miecz wycinamy
         wcześniej (inaczej byłyby dwa). To przepis dla każdej klasy: odbijamy połowę, która wygląda lepiej;
       - dziurę po mieczu zamykamy przed odbiciem, więc oba biodra mają tę samą łatę. Wycinamy też trójkąty, które tylko
         dotykały miecza (z jelca zostawał krzyżyk na pasku), i obcinamy kolce z brzegu. Łata dostaje punkty w środku,
         wygładzone między brzegami, więc idzie łukiem za paskiem. Każdy jej trójkąt bierze teksturę z najbliższej ściany
         obok i przedłuża jej mapowanie, więc przy pasku widać skórę, a przy płycie stal (`close_smooth`);
       - podszewka w wycięciu tylnej poły: szukana od ściany, w którą trafia promień z tyłu w środku wycięcia, i rozrastana
         po ścianach za nogami, poniżej góry wycięcia (`lining`). Usuwana, a dziura zamykana gładką łatą;
       - luźne paski (`trim`): plik klasy podaje prostopadłościan i punkty na pasku. Odcinamy tylko ten kawałek wewnątrz
         pudełka, do którego da się dojść od ściany najbliższej punktowi, przechodząc po ścianach w środku. Noga, która
         przechodzi przez to samo pudełko, jest osobnym kawałkiem i zostaje cała. Wcześniej usuwaliśmy wszystko w pudełku
         i tak odcięliśmy tył łydek i boki kolan. Każdą ścianę pudełka tniemy jak płaszczyznę przez ten kawałek, więc cięcie
         jest proste, a przekrój zamykamy. Okruchy, które po odcięciu zostają w powietrzu, idą razem z paskiem. Przy odbitym
         ciele każde pudełko działa po obu stronach. Punkty wybieramy, oglądając kawałki w pudełku na pełnej siatce;
       - dziury na wylot w materiale (`depth_holes`): punkt, w którym promień z przodu albo z tyłu sięga o 3 cm głębiej niż
         wszystko w pierścieniu wokół, bo przeleciał przez dziurę do nóg. Wycinamy wąski walec wokół i łatamy obie strony.
         Oba kroki są próbne: zostają tylko wtedy, gdy siatka zamyka się z powrotem, a promień trafia w materiał.
         Szukanie dziur powtarzamy po decymacji, bo ta potrafi otworzyć nową. Wtedy łatamy tylko miejsca, w których pełna
         siatka miała materiał: szczelina między ząbkami postrzępionego brzegu też pokazuje nogę za sobą, a jej łatanie
         zostawiało guz z ząbkiem sterczącym w bok. Szczeliny między zachodzącymi na siebie
         paskami materiału (po bokach ud wojownika) nie są dziurami: promienie wokół trafiają tam na bardzo różnej
         głębokości, a łatanie tylko by je poszerzyło, więc kontrola końcowa je odrzuca;
       - zamknięcie rozdarć na wylot (Tripo robi je jako tunele w tkaninie): szukane po ścianach, które patrzą na siebie, i
         promieniami z ośmiu stron (prześwity i skoki głębokości). Łata dostaje teksturę z brzegu, jeśli brzeg to jeden
         kawałek UV, a inaczej jeden kolor, który na brzegu przeważa. Każde zamknięcie jest próbne i cofa się, jeśli siatka nie domknie się z powrotem;
       - decymacja do budżetu (ciało 100 tys., czyli wojownik zostaje pełną siatką 54 tys.; tarcza 2,5 tys., miecz
         1,5 tys.). Siatka mieszcząca się w budżecie jest tylko czyszczona (podwójne trójkąty, zdegenerowane krawędzie,
         dziury po nich). Odbite ciało jest upraszczane lustrzanie
         względem środka, inaczej jedna strona traciła cienki płat, który druga zachowała. Przy 20 tys. krople i rozdarcia
         tabardu zamieniały się w gwiaździste łaty; 40 tys. trzyma kształt oryginału. Trójkąty, które po niej sięgają przez szew
         UV (rozmazane albo na czarnym tle atlasu), dostają jeden kolor. Podwójne trójkąty po złożeniu siatki są usuwane,
         a dziury po nich zamykane. Na końcu każda część ma 0 otwartych krawędzi;
       - po decymacji usuwamy oderwane okruchy (końcówki postrzępionego brzegu, które straciły połączenie);
       - oczka w klapach leżących na udzie nie są dziurami na wylot, tylko dołkami aż do uda, więc żadne wykrywanie dziur
         ich nie widzi. Plik klasy podaje je w polu `pits` (dno dołka, kierunek patrzenia, głębokość, promień). Ścianki i dno
         są wycinane, a otwór łatany gładko na poziomie klapy;
       - mapy metaliczności i szorstkości z koloru (`metal`, domyślnie 0,6; `pbr: false` wyłącza), zapisane w GLB tak,
         jak czyta je Godot (zielony kanał szorstkość, niebieski metaliczność);
       - nowa tekstura ciała (`bake`, 2048 px; wojownik ma `bake: 0`, czyli zostają tekstury Tripo): uproszczona siatka dostaje własny układ UV, a każdy jej teksel bierze kolor
         pełnej siatki pod sobą (wypalanie w Cycles). Po decymacji trójkąty sięgały przez szwy atlasu Tripo, co dawało
         rozmazane plamy i płaskie łaty; teraz kolor przechodzi płynnie. Ciemne przejście z tyłu ud jest namalowane w samej
         teksturze Tripo i zostaje, dopóki nie zrobimy ciała na nowo w Tripo (`texture_model`).
    3. Tripo: import ciała, `rig_model` (biped) i `retarget_model` z animacjami. Rig robimy raz; po poprawkach ciała nie
       trzeba go powtarzać.
    4. `tools/art/model_assemble.py -- tools/art/classes/<klasa>.json` (Blender), zapisuje model z pola `model`: wagi kości przeniesione z ciała z rigu
       Tripo na nowe ciało (najbliższy punkt, do 4 kości na wierzchołek), klipy w miejscu, broń przypięta do kości, eksport GLB.
       Wagi bierze tylko oryginalna połowa ciała. Odbita połowa dostaje lustrzane wagi (kości L_ i R_ zamienione), więc obie
       strony zginają się tak samo. Część wagi, którą obie nogi ciągną jednakowo (poły między nogami), przechodzi na miednicę.
       Luźny materiał (tylna poła) daleko od kości uda traci wagę nogi płynnie na rzecz miednicy, od 15 cm od kości do
       pełnej przy 21 cm (`loose_cloth`), i tylko wyraźnie nad kolanem (`loose_above_knee`, 12 cm), więc przy rozkroku wisi
       z bioder. Bliżej leżą płyty biodrowe i płyty kolana: one idą za udem, bo przypięte do miednicy wystrzeliwały w kolce.
       Materiał za nogami (`skirt`: brzeg, największy udział uda, odległość za nogami) wisi jak spódnica: z miednicy u góry,
       udo po swojej stronie coraz mocniej ku brzegowi, wygładzone wzdłuż materiału; od tyłu uda wagi przechodzą w to płynnie.
       Poniżej bioder wagi kości nogi są wyostrzane względem siebie (`sharpen_legs`, potęga 6): każdy wierzchołek zostaje
       przy swojej najsilniejszej kości nogi, więc płyta rusza się jak jedna sztywna całość, a zgięcie zostaje w wąskim
       pasie przy stawie. Udział miednicy zostaje bez zmian. Gdy wyostrzanie obejmowało też miednicę, dół przedniego
       tabardu szedł cały za jednym albo drugim udem i rozjeżdżał się w „V”, a krocze łamało się w odłamki. Wagi wokół barków
       są wygładzane po powierzchni (`shoulder_smooth`), żeby pacha nie łamała się w fałdy i kolce.
       Stopy na ziemi: w każdej klatce każdej animacji biodra idą w górę albo w dół tak, żeby najniższy punkt podeszew był na
       z = 0. Bieg dostaje jedno przesunięcie na cały klip, żeby zostały skoki (`airborne`), a leżenie stawia na ziemi
       najniższy punkt całego ciała (`lying`).
       Chwyt miecza: oś ostrza biegnie przez pięść (od małego palca do wskazującego), pochylona o 40° ku kłykciom i o 8° ku
       grzbietowi dłoni (`tilt` i `roll` w pliku klasy). Te kąty wybraliśmy, mierząc kolizje ostrza z ciałem we wszystkich
       klatkach wszystkich animacji: 11 próbek na ok. 1600, a przy chwycie prostym w poprzek dłoni 129.

    Źródła (rig, klipy, części) leżą w `art/warrior_src`.
  - Dalej: modele łucznika i maga w stylu wojownika (z tym samym rigiem i dłońmi), więcej skórek i podmiana części na inne siatki.

| Klasa (z pierwszym punktem) | Podklasa | Umiejętności | Cechy, działają same |
| --- | --- | --- | --- |
| Wojownik (Szarża) | **Strażnik**, tank | Okrzyk bojowy, Wstrząs | Odbicie, Niezłomny, Mur tarcz |
| | **Berserker**, obrażenia z bliska | Wir ostrza, Szał krwi | Krwiopijca, Egzekucja, Rzeź |
| Łucznik (Wielostrzał) | **Snajper**, pojedynczy cel | Strzał przebijający, Odskok, Znamię | Słaby punkt, Pewna ręka |
| | **Tropiciel**, pułapki i ogień | Sidła, Ognista strzała | Odzysk, Wnyki, Płonący grad |
| Mag (Lodowa nova) | **Niszczyciel**, obrażenia obszarowe | Łańcuch błyskawic, Meteor | Żar, Zapłon, Deszcz meteorów |
| | **Kriomanta**, kontrola pola bitwy | Zamieć, Lodowy grobowiec | Wieczna zmarzlina, Roztrzaskanie, Oko zamieci |

- **Dwie ręce (13.12.2026).** Ekwipunek ma miejsce na prawą i lewą rękę. Broń jest jednoręczna (w każdą rękę, na którą
  pozwala klasa), oburęczna (zajmuje obie) albo tylko do lewej ręki (tarcza). Co klasa może trzymać w której ręce, mówi
  `Items.HANDS`, a statystyki ciosu ma każda broń osobno (`Items.LINES`; Poligon stroi je w zakładce balansu „Bronie”).
  - **Wojownik:** miecz (36 co 0,64 s), topór (40 co 0,66 s), tarcza i wielki miecz (64 co 0,95 s, dalszy zasięg, szerszy
    łuk cięcia, więcej kondycji). Topór pasuje też do lewej ręki, więc **dwa topory jak prawdziwy berserker**: ciosy idą na
    zmianę z obu rąk, każdy o 25% szybciej niż jednym toporem. Miecz trzyma się tylko w prawej.
  - **Tarcza** blokuje 80–92% ciosu (zależnie od rzadkości). Bez tarczy prawy przycisk to **parowanie bronią**: zatrzymuje
    połowę ciosu i kosztuje 1,5 raza więcej kondycji. Cechy Odbicie i Mur tarcz działają tylko z tarczą.
  - **Łuk i kostur** zajmują oba miejsca w ekwipunku. Łucznik naciąga cięciwę lewą ręką, mag ma wolną lewą dłoń.
  - Prawy klik zakłada broń: jednoręczna idzie do prawej ręki, a do lewej, gdy prawa jest zajęta i lewa wolna. Oburęczna
    odsyła do plecaka to, co było w lewej ręce, a tarcza odsyła broń oburęczną. Przedmioty da się też przeciągać na
    miejsca w ekwipunku i między rękami. Odebrana broń albo zbroja do pustego miejsca trafia od razu na postać.
  - Inni gracze widzą, co trzymasz. Miecz, topór, wielki miecz i tarcza są na razie z brył (`ToolProps`), każde w uchwycie
    swojej dłoni (`grip_R` / `grip_L`), z palcami zaciśniętymi na trzonku. **Do zrobienia:** modele broni i tarcz oraz
    animacje oburęczne i ciosy lewą ręką.
- **Cztery części pancerza.** Głowa, korpus, dłonie i nogi z obuwiem. Nogi i buty zajmują jeden slot
  i dają razem 38% ochrony kompletu. Można mieszać części obu poziomów swojej klasy.
  Szary komplet daje 5% redukcji obrażeń i 8 życia. Zielony daje 15% i 18 życia.
- **Przetwarzanie.** W piecu wypalasz węgiel i wytapiasz żelazo. Warsztat skórniczo-tkacki przetwarza włókna i skóry. Pył i nasycone tkaniny powstają w alchemii.
- **Szare wyposażenie.** Wojownik szyje przeszywanicę, łucznik lekki kaftan, mag szatę adepta.
  Każdy komplet kosztuje 8 tkanin (16 włókien). Gdy brakuje płótna, łucznik może zastąpić
  2 tkaniny wyprawioną skórą przy szyciu kaftana lub spodni. Pancerze nie wymagają drewna.
- **Zielony ekwipunek solo.** Poniższe sumy obejmują pancerz i broń, u wojownika także tarczę.
  Nie obejmują budowy stanowisk ani amunicji. Każda klasa potrzebuje 4 sztuk twardego drewna z jednego dębu.
  - Wojownik potrzebuje jeszcze 16 rudy, 16 drewna na węgiel, 8 włókien i 2 żywic na żelazny zestaw z kuźni.
  - Łucznik potrzebuje 2 surowych skór, 2 żywic i 15 włókien na zestaw tropiciela z warsztatu.
  - Mag potrzebuje 8 kryształów i 10 włókien na szaty zaklinacza z warsztatu oraz różdżkę z alchemii.
- **Narzędzia.** Żelazna siekiera i żelazny kilof kosztują po 2 sztabki i 4 drewna w kuźni.
  W plecaku automatycznie zastępują kamienne odpowiedniki. Siekiera i kilof dodają 25% pracy
  z przenoszeniem reszty między trafieniami. Jedyny młotek jest kamienny. Służy do budowy i naprawia 20% wytrzymałości za jednostkę surowca.
- **Rzemiosło.** Ręcznie powstają kamienne narzędzia. Warsztat pozwala też wykonać podstawowy
  łuk, strzały, różdżkę i tarczę. Miecz powstaje w kuźni, a mikstury przy stole alchemicznym.
  Pod [Tab] i przy skrzyni wytwarzasz ręcznie. Klawiszem [E] otwierasz wybrane stanowisko.
  Widzisz tylko jego przepisy dostępne dla twojej klasy i odblokowań, nawet gdy obok stoją inne stacje.
  Po oddaleniu się na 5 m wracasz do ręcznego wytwarzania. Gdy w plecaku i skrzyniach
  w promieniu 12 m brakuje materiałów, receptura pozostaje widoczna. Gra wyróżnia braki na czerwono
  i wyłącza przycisk „Wytwórz”. Host ponownie sprawdza warunki przy wytwarzaniu.
- **Wygląd.** Każda część ubioru zmienia odpowiednie fragmenty modelu. Rękawy i rękawice
  widać też z pierwszej osoby. Pozostali gracze widzą założone części, broń i narzędzia.
  Kolor odznaki pancerza zależy od korpusu. Standardowa skórka wraca po zdjęciu danej części.
- **Narzędzie w dłoni.** Inni gracze widzą, co trzymasz: siekierę, kilof, młotek albo broń. Narzędzie trafia do prawej
  dłoni w miejsce broni (`ClassBody.hold`), a tarcza albo druga broń zostaje w lewej; to samo narzędzie (`ToolProps`),
  w tej samej dłoni modelu, jest w widoku z pierwszej osoby. Na razie z brył. Narzędzie, które ma model `models/tools/<narzędzie>.glb`, używa go zamiast brył.
  Model robi `tools/art/tool_prep.py -- tools/art/tools.json` z modelu Tripo: trzonek jest długą osią, głowica jest na
  szerszym końcu, ostrze wskazuje, w którą stronę patrzy głowica, a uchwyt jest w miejscu dłoni.
- **Pasek życia.** Stonowany: cienka ciemna ramka, lekkie cieniowanie, bez połysku. Kolor zależy od życia: pełne to ciemna krew, przy połowie cieplejsza rdza,
  poniżej 30% jaskrawa czerwień i pasek bije jak serce (szybciej, im mniej życia), z lekką czerwoną poświatą. Po ciosie pasek
  błyska i drży, a stracony kawałek zostaje na chwilę (jasny, potem żar) i spływa. Leczenie wypełnia pasek płynnie. Co kilka
  sekund po pasku przechodzi ledwie widoczny refleks.
- **Plan: rola wsparcia.** Leczenie i osłanianie drużyny dostanie później osobna, specjalna rola, dlatego mag nie ma podklasy
  wspierającej. Czekają na nią gotowe w kodzie: Krąg leczenia, Bariera, Źródło i Azyl. Na razie nie ma ich żadna klasa.

## Controls

| Key | Action |
| --- | --- |
| WASD, Shift, Space | move, sprint, jump |
| 1 / 2 / 3 / 4 / 5 | weapon / axe / pickaxe / hammer / drink a health potion |
| C | mage: drink a mana potion |
| 6, 7 | throw a fire bomb, grappling hook (once unlocked in the tree) |
| LMB, RMB | attack (or use the tool; two weapons take turns), class secondary: block with a shield or parry / aim / fireball |
| Q, R, F | abilities (R rotates while placing a piece) |
| E | interact, pick up; hold to revive a team mate |
| Tab | inventory, worn equipment (two hands, four armour pieces) and crafting |
| K | mastery tree of your class: spend points earned during the run |
| Hammer: LMB / RMB | place / build menu. R or wheel turns by 90°, Alt places freely (wheel: 15°), X dismantles |
| Esc | close a screen, pause (solo) |
| F1 | host, debug builds: list of test shortcuts (F6 next phase, F7 resources, F8 boss) |

## Test range (debug builds)

Choose **Dev Tools → Poligon** to start a solo run on a separate profile. The artifact already
stands, the clock is stopped and you are immortal. **F1** opens the tool panel: player, monsters, time, items, building,
live balance values, debug views, abilities in mastery order, class mastery (level, subclass, any mix of single nodes, the free subclass change of the start screen) and
progression tree, a console. The "Gracz" tab sets your health to any share (works while immortal), shows a team list row
of yourself, puts any weapons in your hands (sword and shield, axe and shield, two axes, greatsword, in any rarity) and
puts on a whole armour set of each tier or takes it off (the chest piece icon shows next to the bar); single armour pieces
are in "Przedmioty", which also renews every tree and rock, shows weak points on everything within 30 m and sets the
weak-point damage (×1 turns it off); aiming at a tree or rock shows its strength, loot and whether you are on the weak point. The mannequin in "Podgląd" holds any tool or any of those weapon sets and wears your armour icon above its head.
Keep it up to date: whatever is added to the game must be reachable here. Balance edits last until you leave the range.

**Developer profiles.** In debug builds, **Dev Tools → Profil** switches the account for solo and co-op.
"Mój" (the real one, always on after start), "Testowy" (an account of its own in `profile_dev.json`, normal rules) and
"Wszystko" (everything unlocked, never saved). The "Progresja" tab of the range does the same: "Wszystko" is the default;
"Testowy" turns the cheats off and earns mastery and ash as in a real run. The tab can also jump to a stage, give ash,
open the tree and reset the test account.

| Key | Action |
| --- | --- |
| F2 / F4 | fly through walls (Space up, Ctrl down) / immortality |
| F3 | statistics, plus details of the monster or piece under the crosshair |
| F5 / F8 / F11 | spawn the selected monsters / boss at the crosshair / remove all monsters |
| F6 / F7 | next phase / +30 of every material |
| F9 / F10 | freeze the game / one physics step |
| F12 | teleport to the crosshair |

## Layout

| Path | Contents |
| --- | --- |
| `scripts/data` | all numbers: classes, abilities, mastery trees, progression tree, items, recipes, build pieces, monsters, `tuning.gd` |
| `scripts/core` | autoloads: `Net` (session, lobby), `Settings` (options, account profile), `Sfx` (sounds, music) |
| `scripts/world` | `Game` (phase clock) and systems: world, structures, raid, enemies, projectiles, drops, effects |
| `scripts/player` | movement and health, actions and abilities, inventory, hammer, first-person hands |
| `scripts/dev` | `Devtools`: test range panel, shortcuts and debug drawing |
| `scripts/ui` | menu, lobby, HUD, inventory, build menu; icons are drawn in code |

The host is authoritative for the world, health, items and monsters. A client owns only its own movement, stamina,
mana and cooldowns. Solo is a host without a network peer, so there is one code path. Requests are RPCs named `req_*`.
System nodes have fixed names, because RPC paths must match on every peer.

## Tests

```
godot --headless --path . --fixed-fps 60 res://tests/smoke.tscn        # solo loop, real input, UI clicks
godot --headless --path . --fixed-fps 60 res://tests/sandbox.tscn      # test range and its tools
godot --headless --path . res://tests/coop.tscn -- host                # run both at the same time
godot --headless --path . res://tests/coop.tscn -- client
godot --headless --path . --fixed-fps 60 res://tests/balance.tscn -- mage 6   # a bot plays night 1, prints results
godot --path . --resolution 1920x1080 res://tests/tour.tscn -- <dir>   # screenshots of every screen
```

They write to the game's user data folder; point `APPDATA` somewhere else to keep your profile clean.

## Assumptions made where the GDD is open

- The first day starts when the artifact is placed.
- A run starts with empty hands. Branches and stones lying on the ground ([E]) give wood and stone for the first axe,
  pickaxe, hammer and weapon, crafted by hand in [Tab]. Until then: fists, no abilities. Tools work while carried.
- Dawn restores the artifact and all players to full health and lifts downed players.
- Repair: a fifth of the piece's health per hammer swing, for one unit of its main material. Dismantling returns half.
- Each class starts with one ability. Every mastery level (kills and dawns, kept between runs) gives one point for the
  mastery tree of that class (`scripts/data/mastery.gd`); points can be spent during a run. A player brings at most three
  abilities. Accounts older than the trees keep their level and get the points back to spend.
- Warrior is the easy class. An archer spends crafted arrows, a mage regenerates mana slowly and brews mana potions.
- The progression tree (`scripts/data/progress.gd`) is bought with ash, refunds are free and no node is a percentage bonus.
  Each player builds and crafts what they unlocked; anyone may use the result. Leaving a run pays for nights survived.
- Permanent currency has the working name "popiół dusz".
- A clear field pulls the next group of monsters forward, so a night can end early.

### Serce zamku

Serce zamku to lewitujący ametyst z dwoma szpicami. Nad kamiennym relikwiarzem
obraca się kryształ w otoczeniu sześciu odłamków i 32 drobin. Podwójny puls rozjaśnia
runy, szlif i otoczenie. Cztery złocone ramiona, arkady i mozaika zachowują detale z daleka.
Podstawa podpiera ściany i daje punkty przyciągania na wszystkich czterech bokach, także po obrocie serca.
Przy ustawianiu serca gra sprawdza równy teren i wolne miejsce na pełną obudowę, w tym mury kamienne.
Gniew artefaktu został usunięty z drzewka i interakcji; starszy profil odzyskuje za niego 55 popiołu.
Dotychczasowa pętla dźwiękowa serca pozostaje jedynym jego ambientem.
