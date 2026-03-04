
# Abstract
Dit artikel onderzoekt hoe kleine technische keuzes in softwareontwikkeling onverwacht kunnen uitgroeien tot een wirwar van nieuwe ideeën, afhankelijkheden en complexiteit – het bekende "can of worms"-effect. Aan de hand van praktijkvoorbeelden en reflectie wordt duidelijk hoe scope-creep en keuzestress ontstaan, en hoe je met focus, prioritering (zoals de MoSCoW-methode) en iteratief werken grip kunt houden op een groeiend project.

# Reflectie: Can of Worms – Hoe kleine keuzes snel tot complexiteit leiden

## Inleiding
Als ontwikkelaar kom je vaak op het punt dat een technische keuze – zoals het introduceren van objectgeoriënteerd design – een stroom aan nieuwe ideeën en mogelijkheden losmaakt. Dit artikel is een persoonlijke reflectie op hoe zo'n keuze het project kan verrijken, maar ook kan leiden tot scope-creep en keuzestress.

## Van ImageAsset naar meer
Het begon met de wens om afbeeldingen en hun metadata robuust te beheren. Een OO-aanpak met een ImageAsset-object bleek ideaal: alle logica en metadata op één plek, makkelijk uitbreidbaar en herbruikbaar. Maar al snel ontstond het besef: als dit zo goed werkt voor images, waarom dan niet voor artikelen, pagina's, galleries...?

## Can of worms: steeds meer ideeën
Elke nieuwe feature of refactor brengt nieuwe inzichten. Je ziet kansen voor meer structuur, betere herbruikbaarheid, en een schonere codebase. Maar het risico is dat de scope steeds groter wordt. Je wilt alles OO maken, alles generiek, alles perfect. De ideeën blijven komen – een "can of worms".

## Focus en iteratie
Het is verleidelijk om alles tegelijk te willen aanpakken. Maar de kunst is om gefocust te blijven: documenteer je ideeën, werk iteratief, en pak uitbreidingen op wanneer ze echt waarde toevoegen. Zo houd je het project behapbaar én toekomstbestendig.

## GH Issues: Focus en samenhang

Een praktische manier om focus te houden in een groeiend project is het werken met GitHub Issues (of een vergelijkbaar issue tracking systeem). Door elk onderwerp, idee of refactor als een apart issue te documenteren, kun je:
- Gericht werken aan één onderwerp tegelijk
- Voortgang en besluiten vastleggen
- Ideeën parkeren voor later

Maar er zijn ook catches: in de praktijk grijpen onderwerpen vaak in elkaar. Een refactor in het ene issue beïnvloedt het andere, nieuwe inzichten uit een issue leiden tot nieuwe issues. Het is dus belangrijk om niet alleen issues te gebruiken voor focus, maar ook om samenhang en afhankelijkheden te bewaken.

Door regelmatig te reflecteren en de roadmap bij te werken, houd je het project overzichtelijk én flexibel.

## MoSCoW: Prioriteren en keuzes maken

Een andere waardevolle techniek om grip te houden op groeiende ideeën en wensen is de MoSCoW-methode. Hierbij deel je alle features en taken op in:
- **Must have**: absoluut noodzakelijk voor een werkend product
- **Should have**: belangrijk, maar niet onmisbaar
- **Could have**: leuk of handig, maar optioneel
- **Won't have (this time)**: bewust uitgesloten voor deze fase

Door deze indeling toe te passen op issues, features en refactors, dwing je jezelf om keuzes te maken en de focus te houden op wat nu echt nodig is. Het helpt om scope-creep te voorkomen en om iteratief te werken: eerst de must-haves, daarna de rest.

In de praktijk blijkt dat MoSCoW niet alleen helpt bij planning, maar ook bij het communiceren van prioriteiten binnen het team en naar stakeholders. Het maakt duidelijk wat nu telt, en wat later kan.

Meer info: [MoSCoW-methode op Wikipedia](https://en.wikipedia.org/wiki/MoSCoW_method)

## Software: altijd een momentopname

Tot slot: software is per definitie nooit perfect. Het is altijd een momentopname, een reflectie van de kennis, wensen en keuzes van dat moment. Er zullen altijd bugs zijn, onvolkomenheden, en nieuwe inzichten die tot verbeteringen leiden. Dit is geen zwakte, maar een kenmerk van het vak.

Het accepteren van deze imperfectie helpt om realistische doelen te stellen, stress te verminderen en ruimte te houden voor groei en iteratie. Elke release, elke refactor is een stap vooruit – maar nooit het definitieve eindpunt.

## Conclusie

Objectgeoriënteerd design is een krachtig hulpmiddel voor structuur en uitbreidbaarheid, maar de echte uitdaging zit in onze neiging om steeds méér te willen en alles tegelijk te willen aanpakken. Het is niet de techniek zelf, maar het verlangen naar perfectie, volledigheid en controle die tot scope-creep en keuzestress leidt.

Door bewust te prioriteren (bijvoorbeeld met MoSCoW), te werken met issues en iteratief te ontwikkelen, kun je deze valkuilen vermijden en toch profiteren van de voordelen van een goede architectuur. Focus, documentatie en gefaseerde keuzes zijn de sleutel tot een beheersbaar en succesvol project.
