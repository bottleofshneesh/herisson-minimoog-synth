# Hérisson Minimoog Synth :333

Ein spielbarer Minimoog-inspirierter Synth als Web-App, mit Poly-6-Modus,
Small-Stone-Phaser, Step-Sequencer, Arpeggiator, Cross-Mod-Lab,
FL-Studio-Mobile-Export und MIDI-Support.

**Direkt spielen:** https://bottleofshneesh.github.io/herisson-minimoog-synth/

> Fan- und Lernprojekt. Keine offizielle Moog-App und nicht mit Moog,
> Electro-Harmonix oder Jean-Michel Jarre verbunden.

## Warum das Repo so aufgebaut ist

Es gibt nur **eine** Synth-Quelle der Wahrheit:

```text
web/index.html                         <- der komplette Synth
.github/workflows/pages.yml            <- Auto-Deploy auf GitHub Pages
ios/HerissonMinimoog.swiftpm/          <- dünne iPad-Hülle, kein zweiter Synth
```

Bei jedem Push auf `main` deployed GitHub Actions den Ordner `web/`
automatisch auf GitHub Pages. Die iPad-Hülle lädt beim Start und beim
Tippen auf „Neu laden“ immer diese aktuelle Pages-Version. Synth-Änderungen
müssen deshalb nur in `web/index.html` gemacht werden und kommen danach
automatisch auch auf dem iPad an. Die Swift-Hülle muss nur angefasst werden,
wenn sich die MIDI-Bridge selbst ändert.

Falls GitHub Pages beim ersten Mal noch nicht aktiv ist:
**Repo → Settings → Pages → Build and deployment → Source: GitHub Actions**
auswählen. Danach läuft der Workflow bei jedem Push automatisch.

## Mit MIDI spielen am Computer

1. DP201 einschalten.
2. USB-MIDI-Kabel anschließen:
   - **Interface-IN** vom Kabel in **MIDI OUT** am DP201 stecken.
   - USB-Ende an den Computer stecken.
   - Falls das DP201 USB-to-Host hat, geht auch ein normales USB-Kabel
     direkt vom Piano an den Computer.
3. Synth in **Chrome oder Edge** öffnen:
   https://bottleofshneesh.github.io/herisson-minimoog-synth/
4. Oben **„Sound einschalten“** und danach **„MIDI verbinden“** tippen.
5. MIDI-Erlaubnis geben und spielen :333

Unterstützt werden unter anderem Note On/Off mit Velocity, Sustain-Pedal
(CC64), Pitch-Bend, Mod-Wheel (CC1), Cutoff (CC74), Kanalwahl und
Oktav-Shift. Mono, Poly 6, Arpeggiator und Sequencer-Transpose reagieren
auf die echten Tasten.

## Mit MIDI spielen auf dem iPad

Safari auf iPad/iPhone unterstützt kein Web MIDI. Deshalb gibt es die
kleine native Hülle in `ios/HerissonMinimoog.swiftpm`. Sie zeigt denselben
Web-Synth in einer WKWebView und schickt CoreMIDI-Events vom DP201 direkt
in denselben Synth-Code.

### Einmalig einrichten

1. Swift Playgrounds auf dem iPad installieren.
2. Dieses Repo auf das iPad holen, zum Beispiel über die GitHub-App,
   Working Copy oder als ZIP über Dateien.
3. Den Ordner `ios/HerissonMinimoog.swiftpm` in Swift Playgrounds öffnen.
4. Oben auf **Run / Ausführen** tippen.
5. DP201 einschalten und verkabeln:
   - **Interface-IN** vom USB-MIDI-Kabel in **MIDI OUT** am DP201.
   - USB-Ende per USB-C-Adapter oder Hub ans iPad.
6. In der App oben **„Sound einschalten“** tippen und spielen.

Oben in der Hülle steht, ob ein MIDI-Gerät gefunden wurde und welche Note
zuletzt ankam. Wenn ein neues Synth-Update auf GitHub liegt, einfach die
App neu starten oder oben **„Neu laden“** tippen. Kein Code kopieren,
kein zweiter Synth, kein manuelles Anpassen :p

Ohne Internet versucht die Hülle, die zuletzt geladene Version aus dem
Cache zu zeigen. Für Auto-Updates braucht sie aber kurz Internet.

## Features

- 3 VCOs mit Drift und Warm-up
- Mono wie das Original oder **Poly 6** für echte Akkorde
- Ladder-Filter, Glide, Legato/Retrigger
- Ring-Modulation, Hard Sync, FM, PWM, Unison
- Zwei LFOs, Arpeggiator und 32-Step-Sequencer
- FX-Rack mit Drive, Chorus, Small Stone, Delay, Reverb und Bit-Crush
- Small Stone mit Rate, Color und 8V-Batterie-Sag
- Patch-Übersicht, Random Patch und Patch als Text kopieren
- FL-Studio-Mobile-Export: One-Shot-WAV, Sequencer-Loop-WAV,
  freie Aufnahme und Sequencer-MIDI
- Web MIDI am Computer/Android und CoreMIDI über die iPad-Hülle

## Entwicklung

Der Synth ist bewusst eine einzelne Datei: `web/index.html`.
Änderungen dort committen und auf `main` pushen. GitHub Actions deployed
danach automatisch auf GitHub Pages, und die iPad-Hülle lädt die neue
Version beim nächsten Start oder Reload.

Bitte keine Tokens, Passwörter oder privaten Daten ins Repo committen.
