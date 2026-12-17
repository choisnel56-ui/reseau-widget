# Widget Réseau

Widget de bureau qui affiche le **trafic réseau en direct** : débit en réception et en envoi, graphique des 60 dernières secondes, latence et applications connectées. Il existe en deux versions, **Windows** et **Linux**, avec le même aspect.

## Télécharger

| | 🪟 **Windows** | 🐧 **Linux** |
|---|---|---|
| Systèmes | Windows 10 et 11 | Debian, Ubuntu, Linux Mint, Fedora… (64 bits) |
| Téléchargement | [**Archive `.zip` du script**](https://github.com/choisnel56-ui/reseau-widget/archive/refs/heads/main.zip) | [**Paquet `.deb` ou archive `.tar.gz`**](https://github.com/choisnel56-ui/reseau-widget-Linux/releases/latest) |
| Code source | ce dépôt | [reseau-widget-Linux](https://github.com/choisnel56-ui/reseau-widget-Linux) |
| Installation et détails | [voir plus bas](#version-windows) | [README de la version Linux](https://github.com/choisnel56-ui/reseau-widget-Linux#installation) |

<table>
<tr>
<td align="center"><img src="docs/screenshots/reseau.png" alt="Widget Réseau sous Windows" height="230"><br><em>Windows</em></td>
<td align="center"><img src="https://raw.githubusercontent.com/choisnel56-ui/reseau-widget-Linux/main/docs/reseau-linux.png" alt="Widget Réseau sous Linux" height="230"><br><em>Linux</em></td>
</tr>
</table>

## Fonctions

| Fonction | Windows | Linux |
|---|:---:|:---:|
| Débit en réception et en envoi, en Mbit/s ou en Mo/s | ✅ | ✅ |
| Graphique des 60 dernières secondes, avec le pic | ✅ | ✅ |
| Latence (connexion TCP vers 1.1.1.1:443) | ✅ | ✅ |
| Applications connectées | ✅ | ✅ (programmes du système regroupés sous « système ») |
| Choix de la carte réseau | ✅ | ✅ |
| Ouvrir Sonde Réseau depuis le menu | ✅ | — (utiliser [SondeReseau](https://github.com/choisnel56-ui/SondeReseau) directement) |
| Largeur réglable en tirant le bord droit, largeur retenue | ✅ | ✅ |
| Opacité réglable | — | ✅ |
| Démarrage automatique depuis le clic droit | — (raccourci dans `shell:startup`) | ✅ |

## Version Windows

### Fonctions

- Débit en réception et en envoi, en Mbit/s ou en Mo/s.
- Graphique des 60 dernières secondes, avec le pic atteint.
- Latence, mesurée par une connexion TCP vers `1.1.1.1:443`.
- Nombre de connexions et applications les plus connectées.
- Choix de la carte réseau.
- Toujours au premier plan, si vous le voulez. On le déplace à la souris. Clic droit : unité, carte réseau, premier plan, ouvrir [Sonde Réseau](https://github.com/choisnel56-ui/SondeReseau) pour une analyse détaillée, réduire, quitter.
- Largeur réglable : tirez le bord droit du widget avec la souris (le texte garde sa taille). La largeur est retenue.

Les réglages sont enregistrés dans `%APPDATA%\ReseauWidget\settings.json`.

### Prérequis

- Windows 10 ou 11, avec Windows PowerShell 5.1 (présent par défaut).
- Facultatif : pour le menu « Ouvrir Sonde Réseau », le dossier `SondeReseau` placé à côté du dossier du widget.

### Utilisation

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File ReseauWidget.ps1
```

**Lancement automatique à l'ouverture de session :** créez un raccourci avec cette commande dans le dossier Démarrage. Pour l'ouvrir, faites `Win+R`, tapez `shell:startup`, puis validez.

### Technologies

- PowerShell 5.1 + WPF (XAML)

## Version Linux

Programme en C# / .NET 10 avec [Avalonia UI](https://avaloniaui.net/), livré en paquet `.deb` ou en archive `.tar.gz`, sans rien d'autre à installer. Installation, utilisation et compilation : voir le [README de reseau-widget-Linux](https://github.com/choisnel56-ui/reseau-widget-Linux#readme).

```bash
sudo apt install ./reseau-widget_1.0.0_amd64.deb
```

## Licence

Distribué sous licence [MIT](LICENSE) : vous pouvez utiliser, copier, modifier et redistribuer ce code librement, à condition de conserver la mention de copyright et le texte de la licence. Le logiciel est fourni « tel quel », sans garantie.
