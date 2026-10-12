Fabric exit-strategie – bevindingen testsessie
==============================================

[[_TOC_]]

Aanleiding
----------

We werken aan een exit-strategie voor Microsoft Fabric: welke onderdelen van ons dataplatform kunnen we zo inrichten dat we minder afhankelijk zijn van Fabric-specifieke componenten? In dat kader zijn de volgende alternatieven getest:
| Onderdeel | Wat is getest | Omgeving |
| --- | --- | --- |
| DuckDB | SQL-engine voor datatransformaties | Single node Python op Fabric |
| Polars | Dataframe-bibliotheek als alternatief voor Pandas/PySpark | Single node Python op Fabric / PySpark |
| DuckDB spatial extension | Geo-bewerkingen als alternatief voor GeoPandas | Single node Python op Fabric |
| Apache Airflow | Orkestratie als alternatief voor Data Factory-pipelines | Fabric (Airflow job) |

* * *

DuckDB en Polars
----------------

### Bevindingen

* **DuckDB werkt zonder bijzonderheden** (Benny).
* **Prestaties hangen af van de omvang van de data** (Kevin). Bij grotere en complexere queries is DuckDB sneller. Bij kleinere datasets zijn Polars en Pandas efficiënter, omdat het inladen van data in DuckDB dan relatief veel tijd kost.
* **Polars is ongeveer 6x sneller dan Pandas.**
* **Verschil in werkwijze:** DuckDB is SQL-georiënteerd, Polars is dataframe-georiënteerd. De keuze hangt dus ook af van hoe het team het liefst werkt.
* **Van PySpark-dataframe naar Polars werkt niet direct.** Dit is getest in een PySpark-notebook; in een single node Python-notebook is dit nog niet getest.

### Samenvatting

|                        | DuckDB                      | Polars         | Pandas     |
| ---------------------- | --------------------------- | -------------- | ---------- |
| Werkwijze              | SQL                         | Dataframe      | Dataframe  |
| Grote/complexe queries | Snelst                      | –              | –          |
| Kleine datasets        | Minder efficiënt (laadtijd) | Efficiënt      | Efficiënt  |
| Snelheid t.o.v. Pandas | –                           | ca. 6x sneller | Referentie |

### Uitzoekpunten

* [ ] Backwards compatibiliteit van Polars en DuckDB op Python 3.12.
* [ ] Conversie PySpark-dataframe naar Polars testen in single node Python.
* [ ] "Amazon DuckDB" – Tijdens sessie Daniel bespreken 

* * *

DuckDB spatial extension
------------------------

### Bevindingen

* **DuckDB spatial is memory-efficiënter dan GeoPandas en werkt prima** (Kevin).
* **Spatial join op 900.000 objecten** (Daan): DuckDB 5 seconden tegenover 7 seconden in GeoPandas. Bij polygonen verwachten we dat dit verschil groter wordt.
* **Punt-in-polygoon: welke objecten liggen binnen de gemeentegrens van Rotterdam?** Hier was GeoPandas juist ca. 6x sneller (12 tegenover 74).

### Samenvatting

| Test                                    | DuckDB spatial | GeoPandas | Sneller            |
| --------------------------------------- | -------------- | --------- | ------------------ |
| Spatial join, 900k objecten             | 5 s            | 7 s       | DuckDB             |
| Objecten binnen gemeentegrens Rotterdam | 74             | 12        | GeoPandas (ca. 6x) |
| Geheugengebruik                         | Lager          | Hoger     | DuckDB             |

> De resultaten wijzen niet eenduidig één kant op: welke tool sneller is, hangt af van het type bewerking.

* * *

Apache Airflow
--------------

### Bevindingen

**Voordelen**

* Duidelijk overzicht van wat wanneer heeft gedraaid en wat wanneer is gefaald (Benny).
* Overzicht over meerdere pipelines op één plek.
* Alles wordt als code vastgelegd, met monitoring op één plek.
  **Nadelen**
* Het opzetten was lastig, met name rond service principals en security groups.
* De UI is lastiger dan die van de basis Data Factory.
* Configuratie wordt niet hergebruikt: bij het aanmaken van een tweede job moet alles opnieuw worden ingesteld. Bij 20 jobs rijst de vraag of secrets dan ook 20 keer vervangen moeten worden.
* Airflow draait continu en kost **5 CU non-stop**.

### Uitzoekpunten

* [ ] Hoe kan de job-setup efficiënter, zodat configuratie en secrets hergebruikt worden?
* [ ] Kosten en CU-gebruik beter in kaart brengen.
* [ ] Workspace-opzet voor Airflow: kan één Airflow-omgeving workflows in meerdere workspaces aansturen?

* * *

Overige bevindingen (Fabric algemeen)
-------------------------------------

| Bevinding                                                                                                   | Actie                         |
| ----------------------------------------------------------------------------------------------------------- | ----------------------------- |
| Verbinden met een Warehouse vanuit een andere workspace is niet mogelijk; met een Lakehouse wel.            | Meenemen naar inloopspreekuur |
| Een tabel toevoegen aan een semantisch model op een Warehouse lijkt een nieuw semantisch model te vereisen. | Meenemen naar inloopspreekuur |

* * *

Vervolgstappen
--------------

* [ ] **Sessie met Daniel voorbereiden:** hoe willen we werken met Airflow, en welke voor- en nadelen ziet hij nog? Inclusief een demo tijdens de sessie.
* [ ] **Iceberg versus Delta:** verder uitzoeken als onderdeel van de exit-strategie.
* [ ] Warehouse-vragen meenemen naar het inloopspreekuur.
