# Skypane Weather

A KDE Plasma 6 weather widget with an animated sky, hourly and 7-day forecast, and city search.

Also on the [KDE Store](https://store.kde.org/p/2385780), where you can download it, rate it and leave comments.

## Install
    git clone https://github.com/frondel/Skypane-Weather.git
    cd Skypane-Weather
    kpackagetool6 -t Plasma/Applet -i package

Then add "Skypane Weather" to a panel or the desktop, click it and choose your city.

## Update a source install
From the `Skypane-Weather` folder:

    git pull
    kpackagetool6 -t Plasma/Applet -u package

Then log out and back in to load the new version.

## Notes
- Units and 12/24-hour clock follow your system region; right-click to switch °C/°F.
- Uses the Inter font if installed.
- Search by city name. Some postal codes are missing from the search service.

Weather data by [Open-Meteo.com](https://open-meteo.com/) (CC BY 4.0). Its free API is for non-commercial use.

License: GPL-2.0-or-later
