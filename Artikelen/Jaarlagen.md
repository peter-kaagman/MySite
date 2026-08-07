Ik maak jaarlijk ca 3000 groepen aan. In ons geval is de bron hiervan Magister en het doelsysteem MS Teams, maar eigenlijk doet dat er niet toe.
Vanuit de bron krijg ik per persoon (docent of leerling) een array met de klassen/cluster die gevolgd worden. Bijvoorbeeld: [0v5A.wi, 0v5A.netl, 0v5.men ...]. De "0" staat bij ons voor één van de scholen, v5A zou de A groep van VWO 5 betekenen en alles achter de punt geeft het vak aan. Deze leerling (het is een leerling omdat er verschillende vakken staan) zou dus in de volgende groepen moeten staan:
- EduTeam-2627-0v5A.wi
- EduTeam-2627-0v5A.netl
- EduTeam-2627-0v5A.men
- enz.

Deze provisioning is een tweetraps raket:
- Eerst zorg ik dat de groep bestaat
- Dan zorg ik ervoor dat de juiste personen lid worden met de juiste rol

Omdat het voorkomt dat een leerling in het bron systeem toegevoegd is aan een bepaalde groep, terwijl er nog geen docent voor de groep is, maak ik groepen aan gezien vanuit de docenten.

Het kan dus best voorkomen dat ik een leerling toe wil voegen aan een groep die niet bestaat. Dit wordt niet gezien als fout.

Als ik dus
- Groepen heb aangemaakt gezien vanuit de docenten
- Docenten eigenaar gemaakt heb van de groepen
- Leerlingen lid gemaakt heb al de groep bestaat

Dan heb ik dus een afspiegeling van het rooster.

Door de logica meedere keren per dag toe te passen volg ik ook de, zeker bij de start van het jaar, onvermijdelijke wijzigingen in het bronsysteem.

Alhoewel het rooster dus eigenlijk 1 op 1 gespiegeld wordt in de groepen is dit vaak niet voldoende. Wij kennen bijvoorbeeld combi klassen in het VMBO: kader en tl leerlingen volgen allemaal gelijktijdig de les biologie. In roostercodes ziet dit er zo uit:
- 4T2A-bio
- 4K2A-bio

In de grote bulk match ik de roostercode in het geheel. Voor deze 2 codes zijn dus 2 groepen gemaakt, terwijl ze als één groep les krijgen.

Al heel snel ben ik hiervoor iets gaan gebruiken wat ik jaarlagen ben gaan noemen. In plaats van de letterlijke roostercode gebruik ik wildcards om te matchen. In dit geval zou de wildcard "4%2A-bio" voor beide groepen matchen.

Dit begon allemaal heel simpel met een lijstje met de volgende format:
"4%2A-bio" : "4-combi-2A.bio"
De matchstring gevolgd door de naam van het de te maken goep