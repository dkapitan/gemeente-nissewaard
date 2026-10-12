# Open [TODO: verifiëren]

Bijgewerkt: 12 oktober 2026.

## Management samenvatting

- ADLS Gen2-API ondersteund door andere opslagdiensten.
- Eigen experimenten prijs-prestatieverhouding: bron en meetmethode voor "factor 3 tot 5 goedkoper". Beheergemak ("minder complex") is niet gemeten.
- Werkplezier van data professionals: onderbouwing (werksessie of enquête).
- Migratiepad: ADLS- of S3-compatibele opslag-API bij Nederlandse en Europese cloud service providers, plus de benodigde transformatiecode-aanpassingen in stap 2.

## Referentiearchitectuur (@sec-lakehouse)

- Delta Lake-ondersteuning in Unity Catalog.

## Lakehouse op Fabric (@sec-fabric-lakehouse-compute)

- Migratiekosten van Delta Lake naar Iceberg.
- Python notebooks ondersteunen niet alle Delta Lake-functies (*deletion vectors*, *column mapping*, *type widening*). Toets in de pilot of dit de gemeenten raakt.
- DuckDB `delta`-extensie op OneLake. De DuckDB-documentatie meldt een regressie bij Azure OneLake (`delta-kernel-rs`). Controleer de status van het issue.

- polars en Delta Lake: de bron (delta.io, december 2022) is oud. Controleer `read_delta`, `scan_delta` en `write_delta` met de huidige polars-versie in Fabric Python notebooks.
- Uitgebreide beschrijving van de pilot Delta Lake versus Iceberg in @sec-beproeving-tabelformaat (appendix, nog leeg).

## Orchestrator (@sec-fabric-orchestrator)

- Pilot Fabric Notebooks met scheduling + Apache Hamilton (loopt nog). Werk daarna de sectie bij met de bevindingen en pas het advies aan als de pilot dat vraagt.
- Apache Hamilton: volwassenheid (incubatieproject bij de ASF), OpenLineage-adapter en werking in Fabric Python notebooks.
- Monitoring en herstel van mislukte runs in notebooks versus Airflow.
- Airflow: 5 CU permanent (uit de werksessie, niet in documentatie gevonden). Toets of de *time to live* (pauzeren en hervatten) het verbruik beperkt.
- Hamilton met DuckDB en met Delta Lake in Fabric (combinatie nog niet getest).
- dbt met DuckDB op Fabric (alternatief met Airflow).
- Dagster-integratie met Fabric-items.

## OData (@sec-fabric-odata)

- ISO-publicatie van OData (de ISO-pagina was niet bereikbaar).
- Welke component het OData-endpoint op Fabric levert.
- DCAT-koppeling.

## OpenLineage (@sec-fabric-openlineage)

- Purview en OpenLineage-compatibiliteit (te verifiëren bij Microsoft).
- Fabric Spark en native OpenLineage (alleen gebaseerd op een blog).
- Apache Hamilton en OpenLineage: werking van de adapter.
- Column-level lineage in polars cloud.

## Migratiepad (@sec-migratiepad)

- Stap 2: hoe de data van OneLake naar ADLS Gen2 verhuist, en of de transformatiecode ongewijzigd blijft.
- Stap 2: beheerlast van Kubernetes (AKS) en benodigde kennis bij de data teams.
- Stap 3: aanbod, volwassenheid en kosten van Nederlandse en Europese cloud service providers.
- Diagram migratiepad: de auteur maakt de afbeelding in `images/` (mermaid-bron staat verborgen in `index.qmd`).

## Discussie en aanbevelingen (@sec-discussie-aanbeveling)

- AI-assistants voor de stack, AKI.IO, GitHub CLI en Tara.
