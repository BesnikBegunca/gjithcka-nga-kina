# Gjithçka nga Kina

Koncept funksional nga Besnik Begunca. Klienti e dërgon foton nga telefoni, ekipi ia kthen ofertën nga kompjuteri dhe klienti e ndjek mallin deri në Kosovë.

- `app/` aplikacioni Flutter: iPhone dhe Android (klienti), Mac dhe Windows (paneli i ekipit)
- `server/` FastAPI me SQLite
- `.github/workflows/ndertimi.yml` teston dhe ndërton për të katër sistemet, skedarët dalin te **Actions → Ndërtimi → Artifacts**
- `.github/workflows/apple.yml` e dërgon versionin për iPhone ose Mac në TestFlight

## Versioni prove dhe ai i vërteti

Versionet nga GitHub lidhen me serverin në Railway. Kur ndërtohet pa `API`, aplikacioni punon me kërkesa shembull që ruhen vetëm në pajisje. Për server tjetër:

1. Nise `server/` (p.sh. në Railway) me volum te `/data` dhe variablat `EKIPI_FJALEKALIMI` (së paku 10 shkronja) dhe `SEKRETI` (varg i gjatë i rastit).
2. Te GitHub: Settings → Secrets and variables → Actions → Variables, shto `API` me adresën e serverit, pa `/` në fund.
3. Nise prapë "Ndërtimi".

## Lokalisht

```
cd app
flutter create --org com.besnikbegunca --project-name gjithcka --platforms=ios,android,macos,windows .
dart run tool/setup.dart && flutter pub get && dart run flutter_launcher_icons
flutter run
```

Logoja, fotot e produkteve dhe emri u përkasin Gjithçka nga Kina. Fonti Archivo: licenca OFL te `app/assets/fonts/OFL.txt`.

## Fjalëkalimi i ekipit

I pari është ai te `EKIPI_FJALEKALIMI`. Pastaj ndërrohet te paneli → Cilësimet dhe pajisjet e tjera dalin vetë. Nëse harrohet: shto në server `RIVENDOS=1`, rindize, hyr me `EKIPI_FJALEKALIMI`, pastaj hiqe variablën.
