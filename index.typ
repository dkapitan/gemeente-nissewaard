// Simple numbering for non-book documents
#let equation-numbering = "(1)"
#let callout-numbering = "1"
#let subfloat-numbering(n-super, subfloat-idx) = {
  numbering("1a", n-super, subfloat-idx)
}

// Theorem configuration for theorion
// Simple numbering for non-book documents (no heading inheritance)
#let theorem-inherited-levels = 0

// Theorem numbering format (can be overridden by extensions for appendix support)
// This function returns the numbering pattern to use
#let theorem-numbering(loc) = "1.1"

// Default theorem render function
#let theorem-render(prefix: none, title: "", full-title: auto, body) = {
  if full-title != "" and full-title != auto and full-title != none {
    strong[#full-title.]
    h(0.5em)
  }
  body
}
// Some definitions presupposed by pandoc's typst output.
#let content-to-string(content) = {
  if content.has("text") {
    content.text
  } else if content.has("children") {
    content.children.map(content-to-string).join("")
  } else if content.has("body") {
    content-to-string(content.body)
  } else if content == [ ] {
    " "
  }
}

#let horizontalrule = line(start: (25%,0%), end: (75%,0%))

#let endnote(num, contents) = [
  #stack(dir: ltr, spacing: 3pt, super[#num], contents)
]

#show terms.item: it => block(breakable: false)[
  #text(weight: "bold")[#it.term]
  #block(inset: (left: 1.5em, top: -0.4em))[#it.description]
]

// Some quarto-specific definitions.

#show raw.where(block: true): set block(
    fill: luma(230),
    width: 100%,
    inset: 8pt,
    radius: 2pt
  )

#let block_with_new_content(old_block, new_content) = {
  let fields = old_block.fields()
  let _ = fields.remove("body")
  if fields.at("below", default: none) != none {
    // TODO: this is a hack because below is a "synthesized element"
    // according to the experts in the typst discord...
    fields.below = fields.below.abs
  }
  block.with(..fields)(new_content)
}

#let empty(v) = {
  if type(v) == str {
    // two dollar signs here because we're technically inside
    // a Pandoc template :grimace:
    v.matches(regex("^\\s*$")).at(0, default: none) != none
  } else if type(v) == content {
    if v.at("text", default: none) != none {
      return empty(v.text)
    }
    for child in v.at("children", default: ()) {
      if not empty(child) {
        return false
      }
    }
    return true
  }

}

// Subfloats
// This is a technique that we adapted from https://github.com/tingerrr/subpar/
#let quartosubfloatcounter = counter("quartosubfloatcounter")

#let quarto_super(
  kind: str,
  caption: none,
  label: none,
  supplement: str,
  position: none,
  subcapnumbering: "(a)",
  body,
) = {
  context {
    let figcounter = counter(figure.where(kind: kind))
    let n-super = figcounter.get().first() + 1
    set figure.caption(position: position)
    [#figure(
      kind: kind,
      supplement: supplement,
      caption: caption,
      {
        show figure.where(kind: kind): set figure(numbering: _ => {
          let subfloat-idx = quartosubfloatcounter.get().first() + 1
          subfloat-numbering(n-super, subfloat-idx)
        })
        show figure.where(kind: kind): set figure.caption(position: position)

        show figure: it => {
          let num = numbering(subcapnumbering, n-super, quartosubfloatcounter.get().first() + 1)
          show figure.caption: it => block({
            num.slice(2) // I don't understand why the numbering contains output that it really shouldn't, but this fixes it shrug?
            [ ]
            it.body
          })

          quartosubfloatcounter.step()
          it
          counter(figure.where(kind: it.kind)).update(n => n - 1)
        }

        quartosubfloatcounter.update(0)
        body
      }
    )#label]
  }
}

// callout rendering
// this is a figure show rule because callouts are crossreferenceable
#show figure: it => {
  if type(it.kind) != str {
    return it
  }
  let kind_match = it.kind.matches(regex("^quarto-callout-(.*)")).at(0, default: none)
  if kind_match == none {
    return it
  }
  let kind = kind_match.captures.at(0, default: "other")
  kind = upper(kind.first()) + kind.slice(1)
  // now we pull apart the callout and reassemble it with the crossref name and counter

  // when we cleanup pandoc's emitted code to avoid spaces this will have to change
  let old_callout = it.body.children.at(1).body.children.at(1)
  let old_title_block = old_callout.body.children.at(0)
  let children = old_title_block.body.body.children
  let old_title = if children.len() == 1 {
    children.at(0)  // no icon: title at index 0
  } else {
    children.at(1)  // with icon: title at index 1
  }

  // TODO use custom separator if available
  // Use the figure's counter display which handles chapter-based numbering
  // (when numbering is a function that includes the heading counter)
  let callout_num = it.counter.display(it.numbering)
  let new_title = if empty(old_title) {
    [#kind #callout_num]
  } else {
    [#kind #callout_num: #old_title]
  }

  let new_title_block = block_with_new_content(
    old_title_block,
    block_with_new_content(
      old_title_block.body,
      if children.len() == 1 {
        new_title  // no icon: just the title
      } else {
        children.at(0) + new_title  // with icon: preserve icon block + new title
      }))

  align(left, block_with_new_content(old_callout,
    block(below: 0pt, new_title_block) +
    old_callout.body.children.at(1)))
}

// 2023-10-09: #fa-icon("fa-info") is not working, so we'll eval "#fa-info()" instead
#let callout(body: [], title: "Callout", background_color: rgb("#dddddd"), icon: none, icon_color: black, body_background_color: white) = {
  block(
    breakable: false, 
    fill: background_color, 
    stroke: (paint: icon_color, thickness: 0.5pt, cap: "round"), 
    width: 100%, 
    radius: 2pt,
    block(
      inset: 1pt,
      width: 100%, 
      below: 0pt, 
      block(
        fill: background_color,
        width: 100%,
        inset: 8pt)[#if icon != none [#text(icon_color, weight: 900)[#icon] ]#title]) +
      if(body != []){
        block(
          inset: 1pt, 
          width: 100%, 
          block(fill: body_background_color, width: 100%, inset: 8pt, body))
      }
    )
}

// Margin layout support using marginalia package
#import "@preview/marginalia:0.3.1" as marginalia: note, notefigure, wideblock

// Render footnote as margin note using standard footnote counter
// Used via show rule: #show footnote: it => column-sidenote(it.body)
// The footnote element already steps the counter, so we just display it
#let column-sidenote(body) = {
  context {
    let num = counter(footnote).display("1")
    // Superscript mark in text
    super(num)
    // Content in margin with matching number
    note(
      alignment: "baseline",
      shift: auto,
      counter: none,  // We display our own number from footnote counter
    )[
      #super(num) #body
    ]
  }
}

// Note: Margin citations are now emitted directly from Lua as #note() calls
// with #cite(form: "full") + locator text, preserving citation locators.

// Utility: compute padding for each side based on side parameter
#let side-pad(side, left-amount, right-amount) = {
  let l = if side == "both" or side == "left" or side == "inner" { left-amount } else { 0pt }
  let r = if side == "both" or side == "right" or side == "outer" { right-amount } else { 0pt }
  (left: l, right: r)
}

// body-outset: extends ~15% into margin area
#let column-body-outset(side: "both", body) = context {
  let r = marginalia.get-right()
  let out = 0.15 * (r.sep + r.width)
  pad(..side-pad(side, -out, -out), body)
}

// page-inset: wideblock minus small inset from page boundary
#let column-page-inset(side: "both", body) = context {
  let l = marginalia.get-left()
  let r = marginalia.get-right()
  // Inset is a small fraction of the extension area (wideblock stops at far)
  let left-inset = 0.15 * l.sep
  let right-inset = 0.15 * (r.sep + r.width)
  wideblock(side: side)[#pad(..side-pad(side, left-inset, right-inset), body)]
}

// screen-inset: full width minus `far` distance from edges
#let column-screen-inset(side: "both", body) = context {
  let l = marginalia.get-left()
  let r = marginalia.get-right()
  wideblock(side: side)[#pad(..side-pad(side, l.far, r.far), body)]
}

// screen-inset-shaded: screen-inset with gray background
#let column-screen-inset-shaded(body) = context {
  let l = marginalia.get-left()
  wideblock(side: "both")[
    #block(fill: luma(245), width: 100%, inset: (x: l.far, y: 1em), body)
  ]
}

// syntax highlighting functions from skylighting:
/* Function definitions for syntax highlighting generated by skylighting: */
#let EndLine() = raw("\n")
#let Skylighting(fill: none, number: false, start: 1, sourcelines) = {
   let blocks = []
   let lnum = start - 1
   let bgcolor = rgb("#f1f3f5")
   for ln in sourcelines {
     if number {
       lnum = lnum + 1
       blocks = blocks + box(width: if start + sourcelines.len() > 999 { 30pt } else { 24pt }, text(fill: rgb("#aaaaaa"), [ #lnum ]))
     }
     blocks = blocks + ln + EndLine()
   }
   block(fill: bgcolor, width: 100%, inset: 8pt, radius: 2pt, blocks)
}
#let AlertTok(s) = text(fill: rgb("#ad0000"),raw(s))
#let AnnotationTok(s) = text(fill: rgb("#5e5e5e"),raw(s))
#let AttributeTok(s) = text(fill: rgb("#657422"),raw(s))
#let BaseNTok(s) = text(fill: rgb("#ad0000"),raw(s))
#let BuiltInTok(s) = text(fill: rgb("#003b4f"),raw(s))
#let CharTok(s) = text(fill: rgb("#20794d"),raw(s))
#let CommentTok(s) = text(fill: rgb("#5e5e5e"),raw(s))
#let CommentVarTok(s) = text(style: "italic",fill: rgb("#5e5e5e"),raw(s))
#let ConstantTok(s) = text(fill: rgb("#8f5902"),raw(s))
#let ControlFlowTok(s) = text(weight: "bold",fill: rgb("#003b4f"),raw(s))
#let DataTypeTok(s) = text(fill: rgb("#ad0000"),raw(s))
#let DecValTok(s) = text(fill: rgb("#ad0000"),raw(s))
#let DocumentationTok(s) = text(style: "italic",fill: rgb("#5e5e5e"),raw(s))
#let ErrorTok(s) = text(fill: rgb("#ad0000"),raw(s))
#let ExtensionTok(s) = text(fill: rgb("#003b4f"),raw(s))
#let FloatTok(s) = text(fill: rgb("#ad0000"),raw(s))
#let FunctionTok(s) = text(fill: rgb("#4758ab"),raw(s))
#let ImportTok(s) = text(fill: rgb("#00769e"),raw(s))
#let InformationTok(s) = text(fill: rgb("#5e5e5e"),raw(s))
#let KeywordTok(s) = text(weight: "bold",fill: rgb("#003b4f"),raw(s))
#let NormalTok(s) = text(fill: rgb("#003b4f"),raw(s))
#let OperatorTok(s) = text(fill: rgb("#5e5e5e"),raw(s))
#let OtherTok(s) = text(fill: rgb("#003b4f"),raw(s))
#let PreprocessorTok(s) = text(fill: rgb("#ad0000"),raw(s))
#let RegionMarkerTok(s) = text(fill: rgb("#003b4f"),raw(s))
#let SpecialCharTok(s) = text(fill: rgb("#5e5e5e"),raw(s))
#let SpecialStringTok(s) = text(fill: rgb("#20794d"),raw(s))
#let StringTok(s) = text(fill: rgb("#20794d"),raw(s))
#let VariableTok(s) = text(fill: rgb("#111111"),raw(s))
#let VerbatimStringTok(s) = text(fill: rgb("#20794d"),raw(s))
#let WarningTok(s) = text(style: "italic",fill: rgb("#5e5e5e"),raw(s))



#let article(
  title: none,
  subtitle: none,
  authors: none,
  keywords: (),
  date: none,
  abstract-title: none,
  abstract: none,
  thanks: none,
  cols: 1,
  lang: "en",
  region: "US",
  font: none,
  fontsize: 11pt,
  title-size: 1.5em,
  subtitle-size: 1.25em,
  heading-family: none,
  heading-weight: "bold",
  heading-style: "normal",
  heading-color: black,
  heading-line-height: 0.65em,
  mathfont: none,
  codefont: none,
  linestretch: 1,
  sectionnumbering: none,
  linkcolor: none,
  citecolor: none,
  filecolor: none,
  toc: false,
  toc_title: none,
  toc_depth: none,
  toc_indent: 1.5em,
  doc,
) = {
  // Set document metadata for PDF accessibility
  set document(title: title, keywords: keywords)
  set document(
    author: authors.map(author => content-to-string(author.name)).join(", ", last: " & "),
  ) if authors != none and authors != ()
  set par(
    justify: true,
    leading: linestretch * 0.65em
  )
  set text(lang: lang,
           region: region,
           size: fontsize)
  set text(font: font) if font != none
  show math.equation: set text(font: mathfont) if mathfont != none
  show raw: set text(font: codefont) if codefont != none

  set heading(numbering: sectionnumbering)

  show link: set text(fill: rgb(content-to-string(linkcolor))) if linkcolor != none
  show ref: set text(fill: rgb(content-to-string(citecolor))) if citecolor != none
  show link: this => {
    if filecolor != none and type(this.dest) == label {
      text(this, fill: rgb(content-to-string(filecolor)))
    } else {
      text(this)
    }
   }

  let has-title-block = title != none or (authors != none and authors != ()) or date != none or abstract != none
  if has-title-block {
    place(
      top,
      float: true,
      scope: "parent",
      clearance: 4mm,
      block(below: 1em, width: 100%)[

        #if title != none {
          align(center, block(inset: 2em)[
            #set par(leading: heading-line-height) if heading-line-height != none
            #set text(font: heading-family) if heading-family != none
            #set text(weight: heading-weight)
            #set text(style: heading-style) if heading-style != "normal"
            #set text(fill: heading-color) if heading-color != black

            #text(size: title-size)[#title #if thanks != none {
              footnote(thanks, numbering: "*")
              counter(footnote).update(n => n - 1)
            }]
            #(if subtitle != none {
              parbreak()
              text(size: subtitle-size)[#subtitle]
            })
          ])
        }

        #if authors != none and authors != () {
          let count = authors.len()
          let ncols = calc.min(count, 3)
          grid(
            columns: (1fr,) * ncols,
            row-gutter: 1.5em,
            ..authors.map(author =>
                align(center)[
                  #author.name \
                  #author.affiliation \
                  #author.email
                ]
            )
          )
        }

        #if date != none {
          align(center)[#block(inset: 1em)[
            #date
          ]]
        }

        #if abstract != none {
          block(inset: 2em)[
          #text(weight: "semibold")[#abstract-title] #h(1em) #abstract
          ]
        }
      ]
    )
  }

  if toc {
    let title = if toc_title == none {
      auto
    } else {
      toc_title
    }
    block(above: 0em, below: 2em)[
    #outline(
      title: toc_title,
      depth: toc_depth,
      indent: toc_indent
    );
    ]
  }

  doc
}

#set table(
  inset: 6pt,
  stroke: none
)
#show emph: it => box(skew(ax: -9deg, reflow: true, it.body))
#import "@preview/fontawesome:0.5.0": *
// Transform footnotes to sidenotes
#show footnote: it => column-sidenote(it.body)
#show footnote.entry: none
#let brand-color = (
  background: rgb("#fafafa"),
  foreground: rgb("#161616"),
  mofo-black: rgb("#161616"),
  mofo-blue: rgb("#23a5e9"),
  mofo-cyan: rgb("#7dedf6"),
  mofo-green: rgb("#20c376"),
  mofo-orange: rgb("#f06c12"),
  mofo-paper: rgb("#fafafa"),
  mofo-red: rgb("#d13109"),
  mofo-yellow: rgb("#eed800"),
  primary: rgb("#23a5e9"),
  srdp-beige: rgb("#f1ece1")
)
#let brand-color-background = (
  background: color.mix((brand-color.background, 15%), (brand-color.background, 85%)),
  foreground: color.mix((brand-color.foreground, 15%), (brand-color.background, 85%)),
  mofo-black: color.mix((brand-color.mofo-black, 15%), (brand-color.background, 85%)),
  mofo-blue: color.mix((brand-color.mofo-blue, 15%), (brand-color.background, 85%)),
  mofo-cyan: color.mix((brand-color.mofo-cyan, 15%), (brand-color.background, 85%)),
  mofo-green: color.mix((brand-color.mofo-green, 15%), (brand-color.background, 85%)),
  mofo-orange: color.mix((brand-color.mofo-orange, 15%), (brand-color.background, 85%)),
  mofo-paper: color.mix((brand-color.mofo-paper, 15%), (brand-color.background, 85%)),
  mofo-red: color.mix((brand-color.mofo-red, 15%), (brand-color.background, 85%)),
  mofo-yellow: color.mix((brand-color.mofo-yellow, 15%), (brand-color.background, 85%)),
  primary: color.mix((brand-color.primary, 15%), (brand-color.background, 85%)),
  srdp-beige: color.mix((brand-color.srdp-beige, 15%), (brand-color.background, 85%))
)
#set page(fill: brand-color.background)
#set text(fill: brand-color.foreground)
#set table.hline(stroke: (paint: brand-color.foreground))
#set line(stroke: (paint: brand-color.foreground))
#let brand-logo = (:)
#set text()
#show heading: set text(font: ("Mozilla Headline",), weight: 600, fill: rgb("#161616"), )
#show raw.where(block: false): set text(fill: rgb("#23a5e9"), )
#show raw.where(block: true): set text(fill: rgb("#23a5e9"), )
#show link: set text(fill: rgb("#d13109"), )

#set page(
  paper: "a4",
  // Margins handled by marginalia.setup below
  numbering: none,
  columns: 1,
)
// Configure marginalia page geometry (functions defined in definitions.typ)
#show: marginalia.setup.with(
  inner: (
    far: 25mm,
    width: 0in,
    sep: 0in,
  ),
  outer: (
    far: 15mm,
    width: 2in,
    sep: 0.25in,
  ),
  top: 1.25in,
  bottom: 1.25in,
  book: false,
  clearance: 12pt,
)

#show: doc => article(
  title: [Op weg naar data interoperabiliteit en digitale soevereiniteit],
  subtitle: [Verkenning van inrichtingskeuzes Microsoft Fabric],
  authors: (
    ( name: [Daniel Kapitan],
      affiliation: [],
      email: [] ),
    ),
  date: [12 oktober 2026],
  lang: "nl",
  region: "NL",
  font: ("Mozilla Text",),
  fontsize: 10pt,
  heading-family: ("Mozilla Headline",),
  heading-weight: 600,
  heading-color: rgb("#161616"),
  sectionnumbering: "1.1.",
  codefont: ("Fira Code",),
  toc_title: [Inhoudsopgave],
  toc_depth: 3,
  doc,
)
#set page(number-align: right)
#set footnote.entry(separator: none)
#show heading.where(level: 1): set block(below: 1.5em)
#show heading.where(level: 2): set block(below: 1em)

#pagebreak()
#show heading.where(level: 2): set block(above: 2.5em)
#show heading.where(level: 1): set text(size: 13pt)
#show heading.where(level: 2): set text(size: 11pt)
#show heading.where(level: 3): set text(size: 10.5pt)
#show strong: it => text(weight: 500, it.body)
#show footnote: it => context {
  let num = counter(footnote).display("1")
  super(num)
  note(
    alignment: "baseline",
    shift: auto,
    counter: none,
    text-style: (size: 8pt, style: "normal", weight: "regular"),
  )[#super(num) #it.body]
}
#set page(numbering: "1", number-align: right)
#show outline.entry.where(level: 1): set block(above: 1.5em)
#outline(
    title: [Inhoudsopgave],
    depth: 2
)
#pagebreak()
#heading(level: 1, numbering: none)[Managementsamenvatting]
<managementsamenvatting>
De gemeenten Hoeksche Waard, Nissewaard en Voorne aan Zee bouwen samen een dataplatform op basis van Microsoft Fabric. Dit gedeelde fundament bevordert efficiëntie en kennisdeling. Tegelijk vraagt de groeiende politiek-bestuurlijke noodzaak voor digitale soevereiniteit om expliciete keuzes. Dat levert een spanningsveld op: hoe benutten de gemeenten de schaalbaarheid van Microsoft Fabric, zonder de regie over hun data en infrastructuur structureel uit handen te geven?

Dit conceptrapport presenteert een routekaart om #emph[vendor lock-in] te beperken via een #emph[exitstrategie by design]. De voorgestelde inrichting beoogt hergebruik van data en code bij vertrek uit Fabric. De gemeenten moeten de uitvoerbaarheid, kosten en resterende afhankelijkheden nog toetsen. De volgende principes vormen de voorkeursrichting, geen vastgestelde componentkeuze:

#heading(level: 2, outlined: false, numbering: none)[Kies consequent voor open standaarden en programmeertalen voor data engineering]
<kies-consequent-voor-open-standaarden-en-programmeertalen-voor-data-engineering>
- Standaardiseer op elk niveau van de architectuur op open technologieën. Sla tabulaire en ruimtelijke data op in open formaten (Apache Parquet en GeoParquet).
- Beproef Delta Lake als voorkeursformaat voor tabellen op OneLake. Vergelijk ondersteuning en configuratie met Apache Iceberg (zie #ref(<sec-beproeving-tabelformaat>, supplement: [Hoofdstuk])).
- Beproef Python notebooks met DuckDB en polars als voorkeursrichting voor transformaties. Vergelijk prestaties, capaciteit en portabiliteit met Spark/PySpark. Ook Spark is open source; de enginekeuze bepaalt niet alleen de afhankelijkheid van Fabric (zie #ref(<sec-fabric-lakehouse-compute>, supplement: [Hoofdstuk])).#footnote[Apache Spark, #link("https://spark.apache.org/faq.html")[FAQ], geraadpleegd 12 oktober 2026: Apache 2.0-licentie en uitvoering buiten beheerde clouddiensten.]
- Vermijd leverancierspecifieke dialecten zoals T-SQL. Dat voorkomt dat logica van de dataverwerking vastzit in gesloten Microsoft-systemen en houdt code overdraagbaar. Deze aanpak sluit aan bij Fabric OneLake, dat Apache Parquet en Delta Lake gebruikt.
- Beproef deze aanpak ook voor geodatatransformaties met DuckDB spatial en GeoParquet. Toets welke GIS-functies aanvullende componenten vereisen (zie #ref(<sec-fabric-geodata>, supplement: [Hoofdstuk]) en #ref(<sec-beproeving-duckdb>, supplement: [Hoofdstuk])).

#pagebreak()
#heading(level: 2, outlined: false, numbering: none)[Evalueer de risico's van specifieke platformcomponenten]
<evalueer-de-risicos-van-specifieke-platformcomponenten>
Beoordeel zowel de openheid van componenten als de afhankelijkheid van de beheerde dienst. OneLake ondersteunt Azure-opslag-API's, maar gebruikt Fabric-specifieke voorzieningen voor rechten en itembeheer.#footnote[Microsoft Learn, #link("https://learn.microsoft.com/en-us/fabric/onelake/onelake-api-parity")[OneLake API parity with Azure Storage], bijgewerkt 14 februari 2025, geraadpleegd 12 oktober 2026.] Vergelijk Purview met alternatieven op lineage-dekking, beheerlast en migratiekosten; sluit het niet uitsluitend vanwege het Atlas-model uit. Purview biedt een beperkte OpenLineage-route in preview (zie #ref(<sec-fabric-openlineage>, supplement: [Hoofdstuk])).#footnote[Microsoft Learn, #link("https://learn.microsoft.com/en-us/purview/data-map-lineage-airflow")[Airflow lineage into Microsoft Purview], bijgewerkt 18 juli 2025, geraadpleegd 12 oktober 2026.] De migratiematrix in #ref(<sec-migratiematrix>, supplement: [Hoofdstuk]) benoemt per onderdeel wat de gemeenten moeten beproeven.

#heading(level: 2, outlined: false, numbering: none)[Kies open koppelvlakken voor consumptie en beheer van data]
<kies-open-koppelvlakken-voor-consumptie-en-beheer-van-data>
Ontwikkel en beheer de business intelligence (BI) laag (ook wel de #emph[metrics layer] genoemd) op een manier die interoperabel is met Apache Ossie.#footnote[#link("https://ossie.apache.org/")[Apache Ossie] is een nieuwe, open standaard voor BI.] Ontsluit data naar afnemers via OData v4 en gebruik FastAPI#footnote[#link("https://fastapi.tiangolo.com/")[FastAPI] is een open source Python-framework voor het bouwen van APIs op basis van type hints en OpenAPI.] en pydantic v2#footnote[#link("https://docs.pydantic.dev/latest/")[Pydantic] is een open source Python-bibliotheek voor datavalidatie. FastAPI gebruikt pydantic voor validatie van requests en responses.] als basis voor het implementeren van APIs en datavalidatie. Power BI kan met bepaalde authenticatiemethoden rechtstreeks koppelen, zonder Power BI data gateway (zie #ref(<sec-fabric-odata>, supplement: [Hoofdstuk])). Derden kunnen de data direct hergebruiken. In de pilot toetsen de gemeenten of een catalogus de data kan opnemen via DCAT. Gebruik daarnaast OpenLineage als standaard voor #emph[data lineage] en metadata.

#heading(level: 2, outlined: false, numbering: none)[Beoogde voordelen en toetsing]
<beoogde-voordelen-en-toetsing>
De voorgestelde inrichting richt zich op vier opbrengsten. De pilots moeten aantonen in hoeverre de gemeenten deze realiseren:

- #strong[Overdraagbaarheid en continuïteit.] Toets of data, code en modellen buiten Fabric bruikbaar blijven, inclusief toegangsbeheer en herstel.
- #strong[Gefaseerde onafhankelijkheid.] Beoordeel per migratiefase welke leveranciersafhankelijkheden verdwijnen en welke nieuwe beheerlast ontstaat.
- #strong[Prijs-prestatieverhouding.] De endjin-benchmark geeft aanleiding om DuckDB te beproeven, maar bewijst geen besparing voor de gemeentelijke workloads. De gepubliceerde tabellen gebruiken verschillende configuraties; #ref(<sec-fabric-lakehouse-compute>, supplement: [Hoofdstuk]) maakt die verschillen expliciet.#footnote[Endjin, #link("https://endjin.com/blog/fabric-performance-benchmarking-spark-versus-python-notebooks")[Fabric performance benchmarking: Spark versus Python notebooks], 22 april 2026.] Gemeentelijke CU-metingen ontbreken; de beschikbare observaties staan in #ref(<sec-pilots>, supplement: [Hoofdstuk]).
- #strong[Werkbaarheid voor ontwikkelteams.] Laat teams ontwikkeltijd, beheerlast en benodigde kennis vergelijken. Presenteer werkplezier pas als voordeel wanneer ervaringen dit onderbouwen.

#heading(level: 2, outlined: false, numbering: none)[Gefaseerd toewerken naar digitale soevereiniteit]
<gefaseerd-toewerken-naar-digitale-soevereiniteit>
Wij adviseren een gefaseerd migratiepad, geen vooraf vastgelegde overstap. Na elke fase beoordelen de gemeenten noodzaak, kosten en aantoonbare overdraagbaarheid (zie #ref(<sec-migratiepad>, supplement: [Hoofdstuk])).

+ #strong[Fabric met zo min mogelijk Microsoft-specifieke code.] Beproef open engines en formaten. Leg resterende afhankelijkheden vast, ook voor BI, identiteit en datagovernance.
+ #strong[Open source stack op Azure.] Beproef uitvoering buiten Fabric, bijvoorbeeld op Azure Kubernetes Service (AKS) met ADLS Gen2. Toon aan welke data en code meegaan. Meet aanpassingen aan planning, toegangsbeheer en andere platformdiensten.
+ #strong[Soevereine cloud service provider.] Beproef vervolgens een Nederlandse of Europese provider tegen vooraf vastgestelde soevereiniteitseisen. Toets opslagtoegang, infrastructuurconfiguratie en beheer opnieuw; een Europese vestigingsplaats is niet het enige selectiecriterium.

Het bronmateriaal beschrijft beproevingen van DuckDB en Airflow, maar bevat geen volledige meetverslagen of uitgevoerde exitproef. #ref(<sec-pilots>, supplement: [Hoofdstuk]) scheidt gerapporteerde observaties van voorgestelde pilots en ontbrekend bewijs. De gemeenten stellen componentkeuzes pas vast na beoordeling van de resultaten.

Door deze ontwerpprincipes vanaf de start toe te passen, richten de gemeenten zich op behoud van regie over data en code. De exitproef in #ref(<sec-exittoets>, supplement: [Hoofdstuk]) moet aantonen of de voorgestelde inrichting een zelfstandige overstap ondersteunt.

#pagebreak()
= Inleiding
<inleiding>
== Een gedeeld datafundament voor drie gemeenten
<een-gedeeld-datafundament-voor-drie-gemeenten>
De gemeenten Hoeksche Waard, Nissewaard en Voorne aan Zee werken samen aan de implementatie van Microsoft Fabric als fundament voor hun gezamenlijk dataplatform. Zij koppelen deze technische inrichting vanaf het begin aan een gedeelde werkwijze, zodat:

- de gemeenten kennis delen;
- dataproducten onderling uitwisselbaar zijn;
- teams vervangbaar en flexibel inzetbaar blijven.

Een belangrijk uitgangspunt is het borgen van digitale soevereiniteit: het vermogen van gemeenten om autonoom regie te voeren over hun data, algoritmes en technologische keuzes, zonder structurele afhankelijkheid van één leverancier of platform. De gemeenten kiezen daarom niet alleen voor wat nu werkt. Ze bepalen ook wat nodig is om in de toekomst zelfstandig te blijven. De gemeenten nemen daarom vanaf de start een exitstrategie mee in het ontwerpproces. Deze strategie biedt een onderbouwde routekaart om afhankelijkheidsrisico's (zoals vendor lock-in) te beheersen. Dat is nodig wanneer technologie verandert, licentiekosten sterk stijgen of Microsoft de strategie rond Fabric wijzigt.

De gemeenten maken bewuste ontwerpkeuzes over de technologische componenten. Is er een open source alternatief beschikbaar? Wat kost migratie bij een overstap? Welke keuzes beperken overdraagbaarheid of hergebruik? Welke versterken samenwerking?

Het doel is een gedragen en vastgesteld document met de ontwerpkeuzes, inclusief hun impact op migratie en beheer. Waar mogelijk delen de gemeenten de resultaten van dit traject met andere overheden via publicatie op het VNG-platform, zodat ook anderen kunnen profiteren van deze aanpak.

== Minimale afhankelijkheid van leveranciers #emph[by design]
<minimale-afhankelijkheid-van-leveranciers-by-design>
Het vroegtijdig ontwerpen van een exitstrategie biedt drie strategische voordelen: 

- #strong[Risicobeheersing:] grip op vendor lock-in en behoud van digitale soevereiniteit. De gemeenten voorkomen ongewenste afhankelijkheid van één leverancier of gesloten platform.
- #strong[Bewuste ontwerpkeuzes:] directe afweging van technische voordelen versus toekomstige migratiekosten en herbruikbaarheid van componenten.
- #strong[Intergemeentelijke continuïteit:] stabiliteit en uitwisselbaarheid, óók als technologie verandert of gemeenten verschillende keuzes maken in hun doorontwikkeling.

Door ontwerpkeuzes te koppelen aan migratie-impact houden de gemeenten ruimte om zelfstandig koers te bepalen voor hun data-infrastructuur.

== Vraagstelling
<vraagstelling>
De gemeenten maken binnen Fabric keuzes over het ontsluiten, verwerken, opslaan en presenteren van data. Wij verdelen deze keuzes in twee categorieën:

+ #strong[Interoperabiliteit kritische keuzes:] keuzes die bepalen of gemeenten elkaars werk kunnen overnemen, tooling herkenbaar blijft, code en modellen overdraagbaar zijn, en teams uitwisselbaar kunnen werken. Deze keuzes raken direct aan herbruikbaarheid, uitwisselbaarheid en digitale soevereiniteit binnen en tussen gemeenten.
+ #strong[Keuzes die de gemeenten wél binnen Fabric moeten maken, maar níet direct raken aan interoperabiliteit:] keuzes die vooral gaan over performance, beheer, kosten, teamvoorkeuren of functioneel gemak, en die geen gevolgen hebben voor samenwerking of overdraagbaarheid. Wel kunnen ze invloed hebben op toekomstig beheer of de mate waarin hergebruik platformonafhankelijk kan worden ingericht.

== Leeswijzer
<leeswijzer>
#ref(<sec-lakehouse>, supplement: [Hoofdstuk]) beschrijft een referentiearchitectuur voor een dataplatform op basis van de lakehouse architectuur. Dit hoofdstuk beschrijft de componenten, legt uit welke standaarden belangrijk zijn en toont hoe een referentie-implementatie met open source componenten eruitziet.

#ref(<sec-fabric-lakehouse>, supplement: [Hoofdstuk]) beschrijft hoe een lakehouse implementatie op Fabric eruitziet en licht de opties en keuzes toe. #ref(<sec-discussie-aanbeveling>, supplement: [Hoofdstuk]) beschrijft hoe de gemeenten Fabric kunnen gebruiken, zodat ze op termijn kunnen overstappen naar data interoperabiliteit en digitale soevereiniteit.

#pagebreak()
= Een lakehouse referentiearchitectuur
<sec-lakehouse>
== De evolutie van dataplatformen
<de-evolutie-van-dataplatformen>
De manier waarop organisaties hun data opslaan en analyseren heeft zich in de afgelopen decennia in drie generaties ontwikkeld, zoals door Armbrust et al.~(2021) is beschreven.#footnote[Armbrust et al.~(2021), #link("https://vldb.org/cidrdb/papers/2021/cidr2021_paper17.pdf")[The Lakehouse: A New Generation of Open Platforms that Unify Data Warehousing and Analytics].] Elke generatie loste een probleem van de vorige op, maar introduceerde daarbij ook weer nieuwe uitdagingen. Deze ontwikkeling helpt om de keuzes rond Microsoft Fabric te plaatsen.

De #strong[eerste generatie], het datawarehouse, ontstond toen organisaties hun gegevens gestructureerd wilden ontsluiten voor rapportages en managementinformatie. Organisaties harmoniseerden alle data volgens strikte regels en laadden die in één centrale, gesloten database. Dat werkte voor tabulaire data, maar opschalen werd al snel duur. Bovendien kon dit type systeem niet omgaan met de groeiende hoeveelheid ongestructureerde data, zoals vrije tekst, beeld en geluid.

De #strong[tweede generatie] voegde daarom een datalake toe: een goedkope, flexibele opslagplaats voor alle ruwe data, gestructureerd en ongestructureerd. Een datalake was destijds minder betrouwbaar en minder snel voor klassieke rapportages. Het oude datawarehouse bleef daarom nodig. Organisaties draaiden zo twee systemen naast elkaar. Dat maakte de architectuur complex en foutgevoelig: organisaties kopieerden data voortdurend heen en weer. Dat leidde tot verouderde gegevens, dubbele administratie en onduidelijkheid over de juiste versie.

De #strong[derde generatie], het lakehouse, combineert de eigenschappen van beide eerdere generaties in één platform. Een softwarelaag boven op de goedkope opslag van een datalake geeft dat datalake de betrouwbaarheid, snelheid en beheersbaarheid die voorheen alleen een datawarehouse bood. Een apart, tweede systeem is niet meer nodig. Rapportages, data science en kunstmatige intelligentie werken rechtstreeks op dezelfde data, opgeslagen in open, niet-merkgebonden formaten. Deze combinatie van eenvoud, lage kosten en open standaarden vormt het uitgangspunt voor dit rapport.

Samengevat ontwikkelen dataplatformen zich van gesloten en monolithisch (eerste generatie), via flexibel maar gefragmenteerd (tweede generatie), naar geïntegreerd en modulair op basis van open standaarden (derde generatie: het lakehouse).

#box(image("images/generations-data-platforms.png"))

#block[
#callout(
body: 
[
- #strong[Architectuur:] Strikte ETL-processen (Extract, Transform, Load) laadden data uit operationele bronsystemen rechtstreeks in een gecentraliseerd, relationeel datawarehouse voor Business Intelligence (BI) en rapportages.
- #strong[Ontwerpprincipes:]
  - Sterke koppeling: Rekenkracht (#emph[compute]) en opslag (#emph[storage]) waren onlosmakelijk met elkaar verbonden, meestal op specifieke on-premises hardware.
  - Schema-on-write & Gesloten formaten: Systemen vereisten strikt gestructureerde data in een propriëtair (gesloten) databaseformaat, voordat die data bruikbaar was.
- #strong[Beperkingen:] Opschalen bij grote hoeveelheden data was kostbaar. Daarnaast was deze architectuur ongeschikt voor ongestructureerde of semi-gestructureerde data (zoals video, audio en tekst), waarvan de hoeveelheid snel toenam.

]
, 
title: 
[
Eerste generatie: het datawarehouse (DWH)
]
, 
background_color: 
color.mix((rgb("#00A047"), 15%), (brand-color.background, 85%))
, 
icon_color: 
rgb("#00A047")
, 
icon: 
none
, 
body_background_color: 
brand-color.background
)
]
#block[
#callout(
body: 
[
- #strong[Architectuur:] Om de kosten te drukken en ongestructureerde data op te vangen, introduceerde men het datalake (eerst Hadoop, later cloud opslag zoals AWS S3). Omdat datalakes destijds echter geen ACID-transacties boden en slecht presteerden op SQL, bleef een datawarehouse noodzakelijk. Dit leidde tot een complexe 'twee-laagse' (two-tier) architectuur: alle ruwe data ging eerst naar het datalake, waarna extra ETL-pipelines een select deel kopieerden naar een downstream datawarehouse (zoals Redshift of Snowflake) voor BI.
- #strong[Ontwerpprincipes:]
  - Ontkoppeling van compute en storage: Vooral in de cloud scheidden organisaties opslag van rekenkracht, wat flexibeler schalen mogelijk maakte.
  - Schema-on-read & Open formaten: Organisaties sloegen data in ruwe vorm op in open bestandsformaten (zoals Apache Parquet of ORC).
- #strong[Beperkingen:] Hoge complexiteit door dubbele administratie. Dit leidde vaak tot data staleness (verouderde data in het warehouse), betrouwbaarheidsproblemen bij het synchroon houden van beide systemen, en gefragmenteerde tooling (BI werkte op het warehouse, terwijl data science/machine learning direct op het onbetrouwbare datalake moest werken).

]
, 
title: 
[
Tweede generatie: een datalake als landingzone voor het datawarehouse
]
, 
background_color: 
brand-color-background.primary
, 
icon_color: 
brand-color.primary
, 
icon: 
none
, 
body_background_color: 
brand-color.background
)
]
#block[
#callout(
body: 
[
- #strong[Architectuur:] De lakehouse-architectuur elimineert de noodzaak voor een aparte datawarehouse-laag bovenop het datalake. Het combineert de beheersbaarheid en SQL-prestaties van een datawarehouse met de lage kosten en flexibiliteit van een datalake in één enkel platform.
- #strong[Ontwerpprincipes:]
  - Transactionele metadatalaag op open opslag: Een open beheersoftwarelaag (zoals Delta Lake of Apache Iceberg) direct op goedkope cloud object storage geeft het datalake warehouse-functies. Voorbeelden zijn ACID-transacties, datagovernance, versiebeheer (time-travel) en schema-enforcement.
  - Direct-Access & Geünificeerd platform: Traditionele BI (met SQL-prestaties dankzij caching en indexering) en data science en Machine Learning (ML) workloads werken rechtstreeks op dezelfde, open opslaglaag. Datakopieën of downstream warehouses zijn niet meer nodig.
- #strong[Beperkingen:] Dit is een relatief nieuwe architectuur. Dat heeft geleid tot een groot aantal tools en technieken. Sinds enkele jaren convergeert de lakehouse architectuur naar een set van open standaarden en open source componenten. Dit is het startpunt van dit rapport.

]
, 
title: 
[
Derde generatie: de lakehouse architectuur
]
, 
background_color: 
color.mix((rgb("#CC1914"), 15%), (brand-color.background, 85%))
, 
icon_color: 
rgb("#CC1914")
, 
icon: 
none
, 
body_background_color: 
brand-color.background
)
]
#pagebreak()
== Definitie van een lakehouse
<definitie-van-een-lakehouse>
De lakehouse architectuur is op dit moment een veel gebruikte (3e generatie) architectuur voor een data & analyse platform. Het platform ondersteunt een breed scala aan databronnen, formaten en verwerkingen. Gebruikers kunnen hun data inladen, opslaan, verwerken en analyseren in een veilige digitale werkomgeving. Hoewel veel organisaties de lakehouse-oplossing gebruiken, bestaat er geen 'officiële' referentiearchitectuur voor een lakehouse.

Schneider et al.~(2024)#footnote[#link("https://link.springer.com/article/10.1007/s42979-024-02737-0")[The Lakehouse: State of the Art on Concepts and Technologies].] bieden een overzicht van de lakehouse-architectuur. We vatten deze samen in de functionele kenmerken op het gebied van opslag & bestandsformaten, en ondersteuning van analytische workloads.

=== Kenmerken opslag en bestandsformaten
<kenmerken-opslag-en-bestandsformaten>
+ #strong[Ontkoppelde rekenkracht (Compute) en opslag (Storage):] De architectuur moet verwerkingsclusters strikt isoleren van de persistente opslaglaag. Dit maakt onafhankelijke elastische schaling van CPU en geheugen mogelijk voor tijdelijke (#emph[transient]) workloads. Er is dan geen over-provisioning en er wordt niet onnodig betaald voor ongebruikte rekenkracht.
+ #strong[Schaalbaar, kostenefficiënt opslagplatform:] De opslaglaag moet draaien op schaalbare, kosteneffectieve gedistribueerde bestandssystemen (bijv. HDFS) of cloud-native objectopslag (bijv. Amazon S3, Azure Blob Storage). Deze systemen verwerken heterogene data op petabyte-schaal.
+ #strong[Open en gestandaardiseerde dataformaten:] Het platform moet data opslaan in open, niet-merkgebonden bestandsformaten (bijv. Apache Parquet, Apache ORC, Apache Avro). Dit voorkomt #emph[vendor lock-in] en geeft diverse query-engines toegang tot dezelfde data.
+ #strong[Tabulaire en kolomgebaseerde lay-outs:] Het platform moet data structureren in een opgedeelde (#emph[chunked]), kolomgebaseerde (#emph[columnar]) lay-out voor analytische efficiëntie. Ingebedde metadata (zoals min/max-statistieken per bestandsblok) optimaliseert filter #emph[push-downs], vectorisatie en het overslaan van data (#emph[data skipping]) tijdens query-uitvoering.

=== Kenmerken ondersteuning voor analytische workloads
<kenmerken-ondersteuning-voor-analytische-workloads>
#block[
#set enum(numbering: "1.", start: 5)
+ #strong[Transactionele integriteit & ACID-garanties:] De architectuur moet ACID-eigenschappen (Atomiciteit, Consistentie, Isolatie, Duurzaamheid) afdwingen via een metadata-/transactiebeheerlaag. Dit voorkomt datacorruptie tijdens gelijktijdige lees- en schrijfbewerkingen en biedt stabiele relationele semantiek.
+ #strong[Schema-handhaving en -evolutie:] Het platform moet binnenkomende data bij het schrijven valideren tegen strikte tabelschema's. Dit garandeert de datakwaliteit voor downstream Business Intelligence (BI). Tegelijkertijd moet het schema-evolutie ondersteunen (bijv. het toevoegen/hernoemen van kolommen) zonder dat volledige tabelherschrijvingen nodig zijn.
+ #strong[Toegankelijkheid voor multi-paradigma engines (SQL & programmatische API's):]
  - #emph[Voor rapportage/OLAP:] Het systeem moet geoptimaliseerde SQL-query-interfaces bieden om traditionele BI-tools en dashboards te bedienen met korte responstijden.
  - #emph[Voor geavanceerde analyses (ML/Data Mining):] Het platform moet directe bestandstoegang toestaan en native programmatische Dataframe-API's (bijv. Spark, Python/Pandas, R) ondersteunen, zodat data scientists efficiënt machine learning-modellen kunnen trainen zonder serialisatie-knelpunten.
+ #strong[Geünificeerde streaming- en batchverwerking:] het opslag- en tabelformaat moet hoogfrequente streaming-inserts met lage latentie (#emph[appends] en #emph[upserts]) kunnen verwerken, naast omvangrijke historische batch-updates, zonder lezers te blokkeren of prestaties te verminderen.
]

#pagebreak()
== Kwaliteitseisen
<kwaliteitseisen>
Naast bovengenoemde functionele kenmerken definiëren wij overkoepelende kwaliteitseisen voor een lakehouse. Deze eisen richten zich op de vijf systemische uitdagingen van conventionele 2-laags (#emph[2-tier]) data-architecturen, waarin een onafhankelijk datalake en datawarehouse parallel draaien.

=== Architecturale eenvoud & onderhoudbaarheid
<architecturale-eenvoud-onderhoudbaarheid>
- #emph[Uitdaging:] Conventionele architecturen vereisen afzonderlijke datalakes en bedrijfseigen (#emph[proprietary]) datawarehouses die parallel werken. Dat leidt tot een complexe infrastructuur en hoge onderhoudskosten.
- #emph[Eis:] Het platform moet opslag en metadatabeheer consolideren in één architecturale laag. Het moet de noodzaak wegnemen om afzonderlijke polyglotte query-engines en infrastructuursilo's te onderhouden. Dat verkleint het risico op software- en systeemfouten.

=== Total cost of ownership
<total-cost-of-ownership>
- #emph[Uitdaging:] Dubbele systemen leiden tot hoge operationele kosten door redundante rekenkracht (#emph[compute]), licenties voor bedrijfseigen warehouse-engines en hoog resourceverbruik.
- #emph[Eis:] Het systeem moet de totale eigendomskosten (TCO) optimaliseren door goedkope objectopslag te gebruiken voor alle fasen van de datalevenscyclus. De compute-infrastructuur moet tijdelijk (#emph[transient]) zijn en naar nul schalen wanneer geen query's draaien.

=== Prestatie-efficiëntie & verminderde latentie (Dataversheid)
<prestatie-efficiëntie-verminderde-latentie-dataversheid>
- #emph[Uitdaging:] Analytische processen in 2-laags opstellingen zijn traag. Pas na extractie uit het datalake, transformatie en laden in het datawarehouse kunnen zakelijke gebruikers er query's op uitvoeren.
- #emph[Eis:] Het systeem moet de end-to-end datalatentie (#emph[Time-to-Insight]) minimaliseren door query's direct uit te voeren op data die in de open lakehouse-opslaglaag binnenkomt. Het moet de noodzaak voor datatussenstappen (#emph[staging]) tussen platforms elimineren.

=== Dataconsistentie & Single Source of Facts
<dataconsistentie-single-source-of-facts>
- #emph[Uitdaging:] Parallelle systemen dwingen tot redundante opslag van meerdere kopieën van dezelfde dataset op beide platforms. Dat leidt tot #emph[data drift], synchronisatieproblemen en versieconflicten.
- #emph[Eis:] De architectuur moet een #emph[Single Source of Facts] afdwingen. Alle workloads (BI, Streaming, AI) moeten dezelfde fysieke bestanden lezen. Dat borgt data-integriteit, consistency en identieke queryresultaten, ongeacht de clientapplicatie.

=== Databetrouwbaarheid & betrouwbaarheid van governance
<databetrouwbaarheid-betrouwbaarheid-van-governance>
- #emph[Uitdaging:] Het synchroniseren van data tussen een afzonderlijk lake en warehouse vereist complexe, kwetsbare ETL/ELT-pipelines. Deze pipelines zijn foutgevoelig. Daardoor raakt de herkomst van data (#emph[data lineage]) onduidelijk en zijn statistieken verouderd of onbetrouwbaar.
- #emph[Eis:] Het systeem moet datatransities abstraheren via uniforme tabelformaten (zoals Iceberg, Delta of Hudi) met ingebouwde #emph[time-travel], auditlogs en dataversionering. Het platform moet centraal beveiligings- en governancebeleid rechtstreeks afdwingen op de opslag- en tabellaag. Dat elimineert foutmodi bij datasynchronisatie en vergroot de nalevingstransparantie (#emph[compliance]).

#pagebreak()
== Open standaarden
<open-standaarden>
Digitale soevereiniteit begint bij de taal en het formaat waarin organisaties data vastleggen en uitwisselen. Zolang een organisatie afhankelijk is van de gesloten, merkgebonden formaten van één leverancier, is haar data 'opgesloten'. Overstappen naar een andere partij betekent dan een kostbaar en risicovol migratietraject. Open standaarden draaien deze afhankelijkheid om. Een open standaard is een publiek gedocumenteerde, niet-merkgebonden afspraak over hoe data wordt opgeslagen, beschreven en getransporteerd. Meerdere leveranciers en open source projecten ondersteunen dezelfde afspraak. Daardoor kunnen verschillende tools dezelfde data lezen en bewerken, zonder dubbele kopieën en zonder vertaalslagen.

#link("https://www.data-landscape.com/")[data-landscape.com] geeft een overzicht van de belangrijkste talen en formaten voor data, geordend naar de functies #emph[definitie], #emph[opslag], #emph[verplaatsing], #emph[transformatie], #emph[vindbaarheid] en #emph[beheer]. Het overzicht toont de standaarden en componenten waaruit organisaties kunnen kiezen voor hun 'data stack': de standaarden, formaten en protocollen #emph[rondom] de data. Die standaarden bepalen of data herbruikbaar, uitwisselbaar en overdraagbaar is. Voor de gemeenten zijn open standaarden daarmee de kern van de exitstrategie. Ze maken het mogelijk om componenten te vervangen, teams uit te wisselen en op termijn van platform te wisselen. De gemeenten hoeven de data dan niet opnieuw op te bouwen.

Voor dit traject beperken we ons tot de open standaarden die relevant zijn voor de opslag en verwerking van tabulaire data binnen een lakehouse. We onderscheiden de volgende lagen en de daarbij relevante standaarden in de kantlijn:

- #strong[Query engine]#footnote[#link("https://datafusion.apache.org/")[Apache DataFusion], #link("https://spark.apache.org/")[Apache Spark], #link("https://duckdb.org/")[DuckDB] en #link("https://pola.rs")[polars].] --- de motor die de data daadwerkelijk bevraagt en bewerkt, hetzij met SQL-queries, hetzij met dataframe-bewerkingen. De keuze van engine bepaalt in belangrijke mate hoe data engineers werken, alsook de performance en kosten.
- #strong[Catalogus- en tabelformaat]#footnote[#link("https://iceberg.apache.org/")[Apache Iceberg], #link("https://hudi.apache.org/")[Apache Hudi], #link("https://delta.io/")[Delta Lake], #link("https://ducklake.select")[DuckLake] en #link("https://lance.org/")[Lance].] --- de laag die losse bestanden logisch samenbrengt tot datasets en tabellen, en die functies als transacties, versiebeheer en schema-evolutie mogelijk maakt. Dit is de laag die het datalake 'warehouse-waardig' maakt (zie #ref(<sec-lakehouse>, supplement: [Hoofdstuk])).
- #strong[Bestandsformaat voor opslag]#footnote[#link("https://parquet.apache.org/")[Apache Parquet], #link("https://orc.apache.org/docs/")[Apache Orc] en #link("https://lance.org/")[Lance].] --- de manier waarop tabulaire data fysiek wordt gecodeerd en op schijf wordt weggeschreven.
- #strong[Geheugenformaat]#footnote[#link("https://arrow.apache.org/")[Apache Arrow].] --- de manier waarop data in het werkgeheugen (RAM) wordt georganiseerd tijdens verwerkingen zorgt ervoor dat verschillende engines data snel en zonder conversie kunnen uitwisselen.
- #strong[Database­connectiviteit]#footnote[#link("https://arrow.apache.org/adbc/current/index.html")[Arrow Database Connectivity (ADBC)].] --- de afspraak over hoe tabulaire data over een netwerk wordt getransporteerd tussen systemen.

Deze standaarden hebben gemeen dat ze #emph[column-oriented] zijn: ze organiseren data per kolom in plaats van per rij. Dat versnelt analytische bewerkingen op grote datasets. De lagen sluiten op elkaar aan: Parquet voor kolomgeoriënteerde opslag, Arrow in het geheugen en ADBC over het netwerk. Zo ontstaat een samenhangend, open fundament waarop verschillende query-engines uitwisselbaar werken.

Verschillende leveranciers bieden een centrale, geüniformeerde datagovernance-laag boven op de open catalogus- en tabelformaten. Databricks heeft hiervoor #link("https://www.unitycatalog.io/")[Unity catalog], Microsoft biedt dit met #link("https://learn.microsoft.com/en-us/fabric/onelake/onelake-overview")[OneLake]. Beiden ondersteunen Apache Iceberg.#footnote[Databricks, #link("https://docs.databricks.com/aws/en/iceberg/")[What is Apache Iceberg in Databricks?], 22 september 2026; Microsoft Learn, #link("https://learn.microsoft.com/en-us/fabric/onelake/onelake-overview")[What is OneLake?], 23 augustus 2026.] Delta Lake-ondersteuning is niet apart geverifieerd #NormalTok("[TODO: verifiëren]");.

== Componenten van een lakehouse platform
<componenten-van-een-lakehouse-platform>
#box(image("images/srdp-component-view.png"))

Om de referentiearchitectuur concreet te maken, beschrijven we een bestaande referentie-implementatie die volledig op open source draait: het #strong[Single Repo Data Platform (SRDP)].#footnote[SRDP -- Single Repo Data Platform, #link("https://docs.srdphub.com/")[documentatie] en #link("https://srdphub.com/")[projectsite]. SRDP is een open source referentieplatform waarin de hier beschreven componenten als samenhangende stack zijn uitgewerkt.] SRDP laat zien hoe open source componenten de functies van een lakehouse-platform invullen en samen één geheel vormen. We lichten de belangrijkste bouwstenen toe.

=== Identiteit en toegang
<identiteit-en-toegang>
Het platform is beveiligd met voorzieningen voor authenticatie en autorisatie. SRDP combineert hiervoor een identity provider (Zitadel) met een reverse proxy (Traefik) en een authenticatie-laag (OAuth2-Proxy). Het platform verifieert elke gebruiker die een dienst benadert eerst via een gestandaardiseerd inlogprotocol (OIDC). Dit borgt dat alleen geautoriseerde gebruikers toegang krijgen en dat beheerders het toegangsbeleid centraal beheren. Dat is een randvoorwaarde voor governance en compliance. Bij Fabric gebruiken de gemeenten Microsoft Azure functionaliteit voor identiteit en toegang.

=== Orchestratie
<orchestratie>
Een orchestrator stuurt de kern van de dataverwerking aan. Dit component bepaalt welke bewerkingen in welke volgorde en op welk moment draaien. SRDP gebruikt hiervoor #strong[Dagster], met een strikte scheiding tussen de gebruikerscode (de pipelines), de webinterface en de achtergrondprocessen die planningen en triggers afhandelen. Deze scheiding maakt het mogelijk om pipeline-code onafhankelijk te updaten en te isoleren. In het Fabric-traject stellen wij voor Fabric Notebooks met scheduling en Apache Hamilton voor deze rol te beproeven (zie #ref(<sec-fabric-orchestrator>, supplement: [Hoofdstuk])). De architectonische functie is dezelfde: het betrouwbaar orchestreren van transformaties.

=== Transformatie en analyse
<transformatie-en-analyse>
Voor het bewerken, analyseren en modelleren van data gaat SRDP uit van Python-gebaseerde datapipelines. Hierin komen de open reken-engines uit #ref(<sec-lakehouse>, supplement: [Hoofdstuk]) samen: Python-code voert transformaties uit met engines als DuckDB en polars, rechtstreeks op de open opslaglaag. DuckLake is de geprefereerde lakehouse component, omdat het gebruik maakt van een transactionele database voor de catalogus en daarmee makkelijker is te implementeren in vergelijking tot Apache Iceberg of Delta Lake.

=== Rapportage en publicatie
<rapportage-en-publicatie>
SRDP ontsluit de resultaten van analyses als rapporten en dashboards. Daarvoor gebruikt SRDP onder andere #strong[Marimo] voor notebooks, en #strong[Streamlit] of #strong[Shiny for Python] voor het maken van dashboards en andere informatieproducten. Rapportage is daarmee een #emph[first-class] onderdeel van het platform en geen losstaande, handmatige stap.

=== Observability
<observability>
OpenLineage en OpenTelemetry worden als standaard gebruikt voor data lineage respectievelijk monitoring van de systemen. Deze standaarden worden door veel open source pakketten ondersteund. Voor OpenLineage wordt Marquez of OpenMetaData geadviseerd, voor OpenTelemetry hebben Grafana en Prometheus de voorkeur.

=== Gedeelde infrastructuur
<gedeelde-infrastructuur>
Onder deze componenten ligt een gedeelde basislaag: een relationele database (in SRDP PostgreSQL) voor de metadata en werkgegevens van de platformdiensten zelf, plus de opslag-, netwerk- en volumelagen waarop alles draait. Belangrijk is dat SRDP zowel lokaal (via Docker Compose) als in de cloud (via Kubernetes/Helm) op dezelfde logische wijze draait.#footnote[Zie de hoofdstukken #link("https://docs.srdphub.com/03-architecture/")[Architecture & Conventions] en #link("https://docs.srdphub.com/04-usage/")[Usage & Verification] van de SRDP-documentatie voor de volledige service-topologie en het gebruik.] Dat onderstreept een principe: de componenten gebruiken open standaarden en containers. Het platform is daardoor niet gebonden aan één omgeving en is verplaatsbaar.

Een lakehouse-platform bestaat dus uit afgebakende, uitwisselbare bouwstenen: identiteit en toegang, orchestratie, transformatie/analyse, rapportage en gedeelde infrastructuur. #ref(<sec-fabric-lakehouse>, supplement: [Hoofdstuk]) laat zien hoe Microsoft Fabric elk van deze functies kan invullen. Steeds geldt de vraag welke invulling de gemeenten het meest onafhankelijk en overdraagbaar houdt.

#pagebreak()
= Een lakehouse gebaseerd op Fabric
<sec-fabric-lakehouse>
Dit hoofdstuk vertaalt de referentiearchitectuur uit #ref(<sec-lakehouse>, supplement: [Hoofdstuk]) naar een voorgestelde invulling met Microsoft Fabric. De kerncomponenten zijn opslag, tabel- en catalogusformaat, compute, orchestratie en lineage. Wij onderscheiden gedocumenteerde productmogelijkheden, gerapporteerde ervaringen en nog te toetsen keuzes. Open formaten en herbruikbare code vormen de voorkeursrichting. De pilots en de exitproef moeten de overdraagbaarheid van de volledige inrichting aantonen.

== Lakehouse: opslag, formaten en compute
<sec-fabric-lakehouse-compute>
De opslaglaag van Fabric draait om #strong[OneLake], een organisatiebreed datalake op basis van Azure Data Lake Storage (ADLS). Fabric gebruikt #strong[Apache Parquet] voor de gegevensbestanden en #strong[Delta Lake] als tabelformaat. OneLake biedt daarnaast toegang tot externe opslag via #emph[shortcuts].#footnote[Microsoft Learn, #link("https://learn.microsoft.com/en-us/fabric/onelake/onelake-overview")[What is OneLake?], bijgewerkt 23 augustus 2026.] Toegang via Azure-opslag-API's kent beperkingen: onder meer rechten en Fabric-items beheert de gebruiker via Fabric-specifieke voorzieningen.#footnote[Microsoft Learn, #link("https://learn.microsoft.com/en-us/fabric/onelake/onelake-api-parity")[OneLake API parity with Azure Storage], bijgewerkt 14 februari 2025, geraadpleegd 12 oktober 2026.]

Open gegevensbestanden zijn daarom slechts één onderdeel van de exitstrategie. De exitproef moet ook metadata, toegangsbeheer en afhankelijkheden van shortcuts toetsen (zie #ref(<sec-exittoets>, supplement: [Hoofdstuk])).

=== Open bestands- en tabelformaat by default
<open-bestands--en-tabelformaat-by-default>
Wij stellen Delta Lake voor als voorkeursformaat vanwege de gedocumenteerde integratie met Fabric.#footnote[Microsoft Learn, #link("https://learn.microsoft.com/en-us/fabric/fundamentals/delta-lake-interoperability")[Delta Lake table format interoperability], bijgewerkt 7 oktober 2026.] Het bronmateriaal noemt de vergelijking met Apache Iceberg nog als open onderzoeksvraag. Het bronmateriaal bevat geen verslag van een vergelijkende pilot. Minder configuratie is daarom geen vastgestelde uitkomst; de voorgestelde vergelijking staat in #ref(<sec-beproeving-tabelformaat>, supplement: [Hoofdstuk]).#footnote[Uit de werksessie: #NormalTok("Bevindingen Exit Strategie Fabric.md");, onderdeel 'Vervolgstappen': 'Iceberg versus Delta: verder uitzoeken'. Een meetdatum, geteste versies en vergelijkingsresultaten ontbreken.]

=== Metadata-virtualisatie is geen bewezen migratiepad
<sec-metadata-migratie>
OneLake kan metadata van Delta Lake en Apache Iceberg virtualiseren voor toegang vanuit andere engines. De omzetting van Delta Lake naar Iceberg levert Iceberg V2-metadata op. Microsoft documenteert beperkingen voor private links, transactieaantallen en ondersteunde tabelkenmerken.#footnote[Microsoft Learn, #link("https://learn.microsoft.com/en-us/fabric/onelake/onelake-iceberg-tables")[Use Iceberg tables with OneLake], bijgewerkt 16 september 2026, geraadpleegd 12 oktober 2026. De bron vereist minder dan 5.000 transacties of commits en beschrijft verschillen tussen beide conversierichtingen.]

Deze toegang bewijst nog niet dat een tabel na vertrek uit OneLake zelfstandig bruikbaar blijft. Iceberg-metadata kan absolute padverwijzingen bevatten; verplaatsing kan herschrijving vereisen.#footnote[Microsoft Learn, #link("https://learn.microsoft.com/en-us/fabric/onelake/onelake-iceberg-tables")[Use Iceberg tables with OneLake], onderdeel 'Iceberg table metadata storage isn't portable', geraadpleegd 12 oktober 2026.] Toets daarom lezen, schrijven, benodigde historie en metadata op de doelomgeving. Bepaal conversiekosten afzonderlijk van de kosten voor een overstap met behoud van Delta Lake (zie #ref(<sec-migratiematrix>, supplement: [Hoofdstuk])).

=== Open compute-engines zijn standaard beschikbaar, met beperkingen
<open-compute-engines-zijn-standaard-beschikbaar-met-beperkingen>
In de #strong[Python notebooks] van Fabric zijn #strong[DuckDB] en #strong[polars] standaard beschikbaar.#footnote[Microsoft Learn, #link("https://learn.microsoft.com/en-us/fabric/data-engineering/using-python-experience-on-notebook")[Using Python experience on a notebook], geraadpleegd 12 oktober 2026.] De door Fabric gepinde #NormalTok("deltalake");-versies ondersteunen niet alle Delta Lake-functies. Microsoft noemt onder meer #emph[deletion vectors], #emph[column mapping] en #emph[type widening].#footnote[Microsoft Learn, #link("https://learn.microsoft.com/en-us/fabric/fundamentals/delta-lake-interoperability")[Delta Lake table format interoperability], bijgewerkt 7 oktober 2026.] Dit zijn backend- en versiegebonden beperkingen, geen algemene beperking van Python notebooks. Leg de geteste versies en tabelkenmerken vast in #ref(<sec-beproeving-tabelformaat>, supplement: [Hoofdstuk]).

=== DuckDB leest en schrijft Delta Lake via de #NormalTok("delta");-extensie
<duckdb-leest-en-schrijft-delta-lake-via-de-delta-extensie>
De extensie is gebouwd op de Delta Kernel. Ze leest Delta-tabellen met #NormalTok("delta_scan()");, ondersteunt #emph[deletion vectors] en #emph[time travel] en kan rijen toevoegen met #NormalTok("INSERT INTO");. DuckDB laadt de extensie bij eerste gebruik automatisch. Microsoft noemt #NormalTok("delta_scan"); in Python notebooks als alleen-lezen workaround voor tabellen met #emph[deletion vectors].#footnote[DuckDB, #link("https://duckdb.org/docs/current/core_extensions/delta")[Delta Extension], geraadpleegd oktober 2026; Microsoft Learn, #link("https://learn.microsoft.com/en-us/fabric/fundamentals/delta-lake-interoperability")[Delta Lake table format interoperability], bijgewerkt 7 oktober 2026.] De DuckDB-documentatie meldt een regressie bij Azure OneLake door een wijziging in #NormalTok("delta-kernel-rs");. De pilot toetst of de extensie op OneLake werkt #NormalTok("[TODO: verifiëren]");.

=== polars leest en schrijft Delta Lake ook
<polars-leest-en-schrijft-delta-lake-ook>
#NormalTok("read_delta"); laadt een tabel direct, #NormalTok("scan_delta"); leest #emph[lazy] en beide ondersteunen #emph[time travel] via de parameter #NormalTok("version");. polars gebruikt hiervoor delta-rs en leest alleen de bestanden die de transactielog aanwijst.#footnote[Delta Lake, #link("https://delta.io/blog/2022-12-22-reading-delta-lake-tables-polars-dataframe/")[Reading Delta Lake Tables into Polars DataFrames], 22 december 2022. De blog is ouder dan de huidige polars-versies; Microsoft Learn bevestigt dat Python notebooks in Fabric #NormalTok("read_delta"); en #NormalTok("write_delta"); met delta-rs als backend uitvoeren en daardoor dezelfde beperkingen kennen.]

=== Afweging van compute en aanbeveling
<sec-compute-afweging>
#strong[Keuze en alternatieven.] De enginekeuze beïnvloedt uitvoering, beheer en hergebruik van transformaties. Vergelijk DuckDB en polars in Python notebooks met Spark/PySpark en Fabric Warehouse. Spark is zelf open source onder Apache 2.0 en kan buiten Fabric draaien.#footnote[Apache Spark, #link("https://spark.apache.org/faq.html")[FAQ], geraadpleegd 12 oktober 2026.] De licentie van een engine is dus iets anders dan afhankelijkheid van de beheerde Fabric-dienst.

#strong[Argumenten.] Vergelijk openheid, beschikbare functies en herbruikbaarheid afzonderlijk van het capaciteitsverbruik. De endjin-benchmark verwerkt circa 30 miljoen rijen, ongeveer 5 GB ruwe CSV-data. De onderstaande medianen komen uit de gepubliceerde tabellen.#footnote[Endjin, #link("https://endjin.com/blog/fabric-performance-benchmarking-spark-versus-python-notebooks")[Fabric performance benchmarking: Spark versus Python notebooks], 22 april 2026, onderdelen 'Configurations', 'Elapsed Time Analysis', 'Execution Time Analysis' en 'CU Cost Analysis'.]

#table(
  columns: (15.79%, 21.05%, 21.05%, 21.05%, 21.05%),
  align: (auto,right,right,right,right,),
  table.header([Engine en configuratie], [Uitvoering (s)], [Opstart (s)], [Totaal (s)], [CU-seconden],),
  table.hline(),
  [DuckDB, 2 vCores], [107,871], [24,356], [133,590], [107,871],
  [DuckDB, 8 vCores], [47,037], [129,215], [---], [188,148],
  [Spark, driver en één executor van elk 8 vCores], [107,091], [18,600], [125,691], [---],
  [Spark, driver en één executor van elk 4 vCores], [149,619], [194,956], [---], [598,478],
)
Een streep betekent dat de waarde niet afzonderlijk in de gebruikte brontabellen staat. De totaaltijden zijn overgenomen, niet berekend door de afzonderlijke medianen op te tellen. De snelste DuckDB-uitvoering gebruikt een andere configuratie dan de DuckDB-run waarvoor de bron een totaaltijd vergelijkt.

De kostentabel geeft circa 5,55 maal zoveel CU-seconden voor de goedkoopste Spark-run als voor de goedkoopste DuckDB-run. De conclusie van de bron noemt echter 4 tot 5 maal; dit rapport volgt de tabelwaarden.#footnote[Berekening op basis van de endjin-kostentabel: 598,478 / 107,871 ≈ 5,55. Dit betreft uitsluitend de beschreven workload en configuraties.] Deze vergelijking bewijst geen besparing op de gemeentelijke capaciteitsrekening of totale eigendomskosten.

#strong[Risico's en beperkingen.] De gerapporteerde gemeentelijke beproevingen bevatten geen DuckDB--Spark-CU-vergelijking (zie #ref(<sec-beproeving-duckdb>, supplement: [Hoofdstuk])). De pilot moet verschillende workloads, benodigde Delta-functies, gelijktijdige verwerking en foutafhandeling vergelijken. Gebruik dezelfde invoer en resultaatcontroles; rapporteer configuratie en opstarttijd afzonderlijk.

#strong[Migratiekosten.] Inventariseer Fabric-specifieke API's, opslagtoegang en planning, ook wanneer de engine open source is. Meet de aanpassingsuren en uitvoering buiten Fabric volgens #ref(<sec-exittoets>, supplement: [Hoofdstuk]).

#strong[Aanbeveling.] Beproef Delta Lake met Python notebooks en DuckDB/polars als voorkeursrichting voor de #emph[transform]-, #emph[model]- en #emph[metrics]-lagen. Vergelijk met Spark/PySpark voordat de gemeenten per workload een keuze vaststellen. De pilotopzet staat in #ref(<sec-beproeving-orchestratie>, supplement: [Hoofdstuk]).

== Orchestrator
<sec-fabric-orchestrator>
#strong[Te toetsen keuze.] Beproef Python notebooks met scheduling en Apache Hamilton, met Fabric voor planning en Hamilton voor transformatieafhankelijkheden. Een lopende Hamilton-pilot is niet bevestigd in het bronmateriaal #NormalTok("[TODO: verifiëren of de pilot inmiddels gestart is]");.

- #strong[Fabric Notebooks met scheduling.] Een notebook draait volgens een schema of als activiteit in een Data Factory-pipeline.#footnote[Microsoft Learn, #link("https://learn.microsoft.com/en-us/fabric/data-engineering/author-execute-notebook")[Develop, execute, and manage Microsoft Fabric notebooks], bijgewerkt 7 augustus 2026.]
- #strong[Apache Hamilton.] Hamilton beschrijft transformaties als Python-functies en bouwt daaruit een DAG. Het is een bibliotheek die draait waar Python draait. Het project is in incubatie bij de Apache Software Foundation (Apache 2.0). Hamilton plant zelf niet, de planning blijft bij Fabric. Hamilton heeft een OpenLineage-adapter (zie #ref(<sec-fabric-openlineage>, supplement: [Hoofdstuk])).#footnote[Apache Hamilton, #link("https://hamilton.apache.org/")[documentatie], geraadpleegd oktober 2026.]

Als alternatief hebben de gemeenten #strong[Apache Airflow] overwogen, dat als managed dienst ('Apache Airflow jobs') binnen Fabric Data Factory beschikbaar is. Fabric draait Airflow 2.10.5 met Python 3.12. Fabric ondersteunt voor Airflow geen private en virtuele netwerken.#footnote[Microsoft Learn, #link("https://learn.microsoft.com/en-us/fabric/data-factory/apache-airflow-jobs-concepts")[Apache Airflow jobs concepts], bijgewerkt 19 juni 2026; Ateko, #link("https://ateko.com/en/blog/from-pipelines-to-power-orchestrating-enterprise-data-with-apache-airflow-and-microsoft-fabric")[From pipelines to power: orchestrating enterprise data with Apache Airflow and Microsoft Fabric].] Airflow is een open source standaard voor workflow-orchestratie en voorkomt afhankelijkheid van de Microsoft-specifieke Fabric Data Factory-pipelines. De beperking voor private netwerken is een risico voor gemeenten met strikte netwerkeisen. De werksessie meldt 5 CU continu verbruik, maar bevat geen meetmethode of meetperiode. Dit is een onbevestigde observatie, geen gemeten uitgangspunt (zie #ref(<sec-beproeving-airflow>, supplement: [Hoofdstuk])). Fabric documenteert pauzeren en hervatten via #emph[time to live]\; meet het effect in de pilot.#footnote[Microsoft Learn, #link("https://learn.microsoft.com/en-us/fabric/data-factory/apache-airflow-jobs-concepts")[Apache Airflow jobs concepts], bijgewerkt 19 juni 2026, geraadpleegd 12 oktober 2026.]

Microsoft documenteert de combinatie #strong[Airflow met dbt op Fabric]. Het voorbeeld gebruikt dbt-fabric 1.9.5 en astronomer-cosmos 1.10.1 op Fabric Data Warehouse en dus niet DuckDB.#footnote[Microsoft Learn, #link("https://learn.microsoft.com/en-us/fabric/data-factory/apache-airflow-jobs-dbt-fabric")[Transform data using dbt with Apache Airflow jobs], bijgewerkt 10 september 2026.] Deze combinatie past bij de gemeenten, omdat #strong[dbt] een veelgebruikt open source framework is (dbt Core, Apache 2.0) voor beheersbare, versiebeheerde transformaties.#footnote[dbt Labs, #link("https://docs.getdbt.com/blog/dbt-core-v2-is-here")[dbt Core v2 is here], 1 juni 2026: eerste alpha van dbt Core 2.0 onder Apache 2.0.] dbt ondersteunt ook #strong[DuckDB] als database-engine. Of dbt met DuckDB op Fabric werkt, toetsen de gemeenten in de pilot #NormalTok("[TODO: verifiëren]");. Zo kan de orchestratielaag aansluiten op de compute-keuze uit #ref(<sec-fabric-lakehouse-compute>, supplement: [Hoofdstuk]): Airflow orchestreert, dbt structureert de transformaties en DuckDB voert ze uit. Alle drie zijn open source.

Ook hebben de gemeenten #strong[Dagster] op Azure overwogen.#footnote[Zie #link("https://dagster.io/vs/dagster-vs-azure-data-factory")[Dagster vs.~Azure Data Factory]. Dagster draait op Azure. De integratie met Fabric-'items' is niet onderzocht #NormalTok("[TODO: verifiëren]");. Op Fabric zelf is Airflow 2.10.5 beschikbaar, niet de 3.0 die assets/DAG's uitgebreider ondersteunt (Microsoft Learn, 19 juni 2026). Let op de ontwikkelingen rond dbt: dbt Core 2.0 is op 1 juni 2026 in alpha verschenen onder Apache 2.0. De Fusion-binary bevat deels propriëtaire code, zie #link("https://docs.getdbt.com/blog/dbt-core-v2-is-here")[dbt Core v2 / Fusion].]

#strong[Argumenten.] Met notebooks en Hamilton willen wij transformatielogica los van de planning ontwikkelen. Vergelijk deze aanpak met Airflow/dbt op beheerlast, afhankelijkheden en hergebruik. Meet capaciteit tijdens uitvoering én tussen runs.

#strong[Risico's en beperkingen.] Hamilton is een incubatieproject; dat is op zichzelf geen oordeel over de stabiliteit van de code.#footnote[Apache Hamilton, #link("https://hamilton.apache.org/")[documentatie en incubatieverklaring], geraadpleegd 12 oktober 2026.] De pilot vergelijkt monitoring, herstart na fouten en beheer van toegangsrechten. Geschiktheid van de volledige combinatie is nog niet aangetoond.

#strong[Migratiekosten.] Bij vertrek uit Fabric moet de planning opnieuw worden ingericht. De exitproef meet hoeveel transformatiecode behouden blijft en welke aanpassingen nodig zijn (zie #ref(<sec-exittoets>, supplement: [Hoofdstuk])).

#strong[Aanbeveling.] Beproef notebooks met Hamilton als voorkeursrichting naast Airflow met dbt. Stel de keuze pas vast na de vergelijking in #ref(<sec-beproeving-orchestratie>, supplement: [Hoofdstuk]).

== OData als standaard koppelvlak
<sec-fabric-odata>
Voor het ontsluiten van data naar afnemers, zowel intern (bijvoorbeeld Power BI) als extern (derde partijen), adviseren wij #strong[OData v4] als standaard koppelvlak. OData (Open Data Protocol) is een open protocol voor het bouwen en gebruiken van REST-API's op data. OASIS heeft het gestandaardiseerd, en het is goedgekeurd als ISO/IEC-standaard.#footnote[OData.org, #link("https://www.odata.org/")[OData]: "standardized by OASIS and approved as an ISO/IEC International Standard". De ISO-publicatie zelf is niet geraadpleegd #NormalTok("[TODO: verifiëren]");.] Het definieert uniform en leverancieronafhankelijk hoe afnemers data opvragen, filteren, pagineren en van metadata voorzien.

Het gebruik van OData als standaard heeft drie voordelen:

- #strong[Koppeling met Power BI zonder gateway, afhankelijk van de authenticatiemethode.] Power BI heeft een native OData-connector. Bij de authenticatiemethoden Anoniem, Web API en organisatieaccount is geen gateway nodig. Bij Basic en Windows is wel een gateway nodig.#footnote[Microsoft Learn, #link("https://learn.microsoft.com/en-us/power-query/connectors/odata-feed")[Power BI OData Feed], bijgewerkt 13 november 2025. Joins over OData kunnen traag zijn.] Een OData-endpoint is een gestandaardiseerde REST-API over HTTP. De datastroom loopt daardoor via het open protocol in plaats van via een leverancierspecifieke tussenlaag. Dat vereenvoudigt de architectuur en vergroot de overdraagbaarheid. Dit document beschrijft niet welke component het OData-endpoint op Fabric levert #NormalTok("[TODO: verifiëren]");.
- #strong[Direct herbruikbaar door derden.] Omdat OData een open, breed ondersteunde standaard is, kunnen andere applicaties en overheden data via OData direct gebruiken, zonder maatwerkkoppelingen.
- #strong[Aansluiting op datacatalogus.] Een OData-service beschrijft zichzelf via een #NormalTok("$metadata");-document. Met deze metadata kunnen beheerders datasets mogelijk via #strong[DCAT] in een catalogus opnemen #NormalTok("[TODO: verifiëren]");. De pilot toetst dit. Dat kan de vindbaarheid en governance verbeteren.

Met OData als standaard koppelvlak ontkoppelen de gemeenten de #emph[consumptie] van data van de onderliggende opslag- en verwerkingskeuzes. Afnemers zien een stabiel, open contract, ongeacht welke engine of welk platform erachter draait.

== Geodata met GeoParquet en DuckDB spatial
<sec-fabric-geodata>
Een belangrijk aandachtspunt voor gemeenten is de verwerking van #strong[geografische data]. Beproef of geodatatransformaties binnen dezelfde open stack kunnen draaien. Beoordeel overige GIS-functies afzonderlijk.

Dat is mogelijk. #strong[DuckDB] beschikt over een #strong[#NormalTok("spatial");-extensie] die geospatiale dataverwerking rechtstreeks in de engine ondersteunt.#footnote[DuckDB, #link("https://duckdb.org/docs/stable/core_extensions/spatial/overview.html")[Spatial Extension]\; zie ook de introductie in de #link("https://duckdb.org/2023/04/28/spatial.html")[blogpost].] Deze extensie voegt een #NormalTok("GEOMETRY");-datatype en een set ruimtelijke functies (#NormalTok("ST_*");) toe. Via GDAL-integratie leest en schrijft ze tientallen geo-formaten. Voor het uitgangspunt van open standaarden is relevant dat DuckDB hiermee ook #strong[GeoParquet] ondersteunt, de open standaard voor het opslaan van geodata in het Parquet-bestandsformaat.

Dit betekent dat de gemeenten geodata volgens dezelfde principes kunnen inrichten als de rest van het lakehouse (zie #ref(<sec-lakehouse>, supplement: [Hoofdstuk]) en #ref(<sec-fabric-lakehouse-compute>, supplement: [Hoofdstuk])):

- #strong[Opslag] in #strong[GeoParquet] --- een open, kolomgeoriënteerd formaat, consistent met de Parquet-keuze voor overige data.
- #strong[Verwerking] met de #strong[DuckDB]-engine in Python notebooks voor ondersteunde ruimtelijke bewerkingen; toets de vereiste functies per workload.

De gerapporteerde geotests laten verschillen per bewerking zien (zie #ref(<sec-beproeving-duckdb>, supplement: [Hoofdstuk])). Ze bewijzen geen volledige GIS-vervanging of lagere beheerlast. Toets verwerking van GeoParquet op OneLake, benodigde aanvullende GIS-functies en uitvoering buiten Fabric voordat de gemeenten deze inrichting vaststellen.

== OpenLineage als standaard voor #emph[data lineage]
<sec-fabric-openlineage>
Data lineage is het inzichtelijk maken van de herkomst en transformatie van data door de hele keten. Het is een kwaliteitseis voor een lakehouse (zie #ref(<sec-lakehouse>, supplement: [Hoofdstuk])). Wij streven naar #strong[OpenLineage] als open standaard, zodat lineage niet van één leverancier afhankelijk wordt en waar mogelijk op #emph[column-level] inzichtelijk is.

#strong[Keuze en alternatieven.] Vergelijk componenten die OpenLineage aanleveren afzonderlijk van de voorziening die deze metadata opslaat en toont. Beproef hiervoor Marquez en beoordeel Purview op de benodigde integraties. Lineage is slechts één onderdeel van datagovernance; beoordeel overige governancefuncties afzonderlijk.

#strong[Microsoft Purview] ondersteunt OpenLineage-inname vanuit Airflow via Azure Event Hubs, in preview. De documentatie noemt Airflow 1.10+ en 2.0--2.7, een beperkte bronnenlijst en geen column-level lineage.#footnote[Microsoft Learn, #link("https://learn.microsoft.com/en-us/purview/data-map-lineage-airflow")[How to get lineage from Airflow into Microsoft Purview], bijgewerkt 18 juli 2025, geraadpleegd 12 oktober 2026.] Dit bewijst geen ondersteuning voor Fabric Airflow 2.10.5 of de voorgestelde DuckDB/Hamilton-combinatie. Vraag bevestiging voor de beoogde versies en bronnen. Het Atlas-model alleen is geen reden om Purview uit te sluiten.

De volgende mogelijkheden en onzekerheden vormen het vertrekpunt voor de pilot:

- #strong[DuckDB:] de communityextensie #NormalTok("duck_lineage"); documenteert OpenLineage-events en column-level lineage. Test de dekking voor de gebruikte Delta-tabellen en bewerkingen op OneLake.#footnote[DuckDB, #link("https://duckdb.org/community_extensions/extensions/duck_lineage.html")[duck\_lineage community extension], geraadpleegd 12 oktober 2026. Leg de gebruikte engine- en extensieversie vast in de pilot.]
- #strong[polars:] beschikbare OpenLineage-ondersteuning en granulariteit zijn nog niet vastgesteld #NormalTok("[TODO: verifiëren]");. Een officiële toezegging over uitsluitend cloudgebaseerde column-level lineage ontbreekt.
- #strong[Apache Hamilton:] de OpenLineage-adapter vereist metadata via de materializer-API voor datasetlineage. Een functie-DAG alleen volstaat niet.#footnote[Apache Hamilton, #link("https://hamilton.apache.org/reference/lifecycle-hooks/OpenLineageAdapter/")[OpenLineageAdapter], geraadpleegd 12 oktober 2026. De documentatie vereist materializers die metadata aanleveren. Leg de gebruikte Hamilton-versie vast.]
- #strong[Spark:] de officiële OpenLineage-integratie ondersteunt column-level lineage. Dat bewijst niet dat Fabric deze integratie standaard meelevert; controleer installatie en ondersteuning in de pilot.#footnote[OpenLineage, #link("https://openlineage.io/docs/integrations/spark/spark_column_lineage")[Spark column-level lineage], documentatieversie 1.53.0, geraadpleegd 12 oktober 2026.]
- #strong[Apache Airflow en dbt:] beide hebben OpenLineage-integraties. Toets welke informatie deze leveren naast de events van de transformatie-engine.#footnote[Apache Airflow, #link("https://airflow.apache.org/docs/apache-airflow-providers-openlineage/stable/index.html")[OpenLineage provider]\; OpenLineage, #link("https://openlineage.io/docs/integrations/dbt/")[dbt integration], geraadpleegd 12 oktober 2026.]

#strong[Argumenten.] OpenLineage biedt een gezamenlijk formaat voor lineage-events. Marquez kan deze events ontvangen, opslaan en visualiseren.#footnote[Marquez, #link("https://marquezproject.ai")[projectdocumentatie], geraadpleegd 12 oktober 2026.] Vergelijk dekking, beheerlast en kosten op dezelfde dataketen; tel niet alleen het aantal beschikbare adapters.

#strong[Risico's en beperkingen.] Beschikbare adapters bewijzen geen volledige ketendekking. Toets consistente datasetidentificatie, kolomafhankelijkheden en verwerking van mislukte runs. Leg ontbrekende schakels vast, ook bij de overgang naar BI en API's (zie #ref(<sec-beproeving-lineage>, supplement: [Hoofdstuk])).

#strong[Migratiekosten.] Meet export en hergebruik van lineage-historie, datasetidentificaties en catalogusmetadata. Neem het beheer van Marquez en eventuele aanvullende integraties mee in de kostenvergelijking.

#strong[Aanbeveling.] Beproef DuckDB/Hamilton met Marquez en vergelijk de dekking met Spark/OpenLineage. Beoordeel de Purview-route op concrete versie- en bronbeperkingen. Stel de lineage-inrichting pas vast nadat #ref(<sec-beproeving-lineage>, supplement: [Hoofdstuk]) de benodigde ketendekking aantoont.

#pagebreak()
= Discussie en aanbevelingen
<sec-discussie-aanbeveling>
== Een open en gestandaardiseerde inrichting van Fabric
<een-open-en-gestandaardiseerde-inrichting-van-fabric>
Wij adviseren drie samenhangende vervolgstappen. De componentkeuzes blijven voorlopig totdat de gemeenten de resultaten en resterende risico's hebben beoordeeld.

=== Vergelijk open engines en tabelformaten op gemeentelijke workloads
<sec-aanbeveling-compute>
Beproef Delta Lake met DuckDB/polars als voorkeursrichting. Vergelijk tabelfuncties en configuratie met Iceberg, en uitvoering en capaciteit met Spark/PySpark (zie #ref(<sec-fabric-lakehouse-compute>, supplement: [Hoofdstuk])). De externe benchmark en lokale observaties onderbouwen geen algemene kostenbesparing. Minder configuratie voor Delta Lake is nog niet aangetoond. Leg resultaten vast volgens #ref(<sec-pilots>, supplement: [Hoofdstuk]).

=== Stel lineage-dekking vast voordat een componentkeuze volgt
<sec-aanbeveling-lineage>
Beproef OpenLineage met DuckDB/Hamilton en Marquez. Vergelijk met Spark/OpenLineage en beoordeel de beperkte Purview-route op de vereiste versies en bronnen (zie #ref(<sec-fabric-openlineage>, supplement: [Hoofdstuk])). Sluit Purview niet uitsluitend vanwege het Atlas-model uit. Leg ontbrekende dataset- en kolomafhankelijkheden vast; zeg geen volledige ketendekking toe voordat de pilot die aantoont.

=== Koppel de orchestratiekeuze aan een uitgevoerde exitproef
<sec-aanbeveling-exit>
Vergelijk notebooks met scheduling en Hamilton met Airflow/dbt (zie #ref(<sec-fabric-orchestrator>, supplement: [Hoofdstuk])). Meet planning, herstel, toegangsbeheer, capaciteit en beheerlast. Voer de gekozen dataketen vervolgens buiten Fabric uit. Stel een definitieve inrichting pas vast na toetsing van de migratiematrix en acceptatiecriteria in #ref(<sec-migratiematrix>, supplement: [Hoofdstuk]) en #ref(<sec-exittoets>, supplement: [Hoofdstuk]).

#pagebreak()
== Migratiepad naar digitale soevereiniteit
<sec-migratiepad>
Wij adviseren een migratiepad in drie fasen, met een afzonderlijk besluit na elke fase. Vergelijk doorgaan binnen Fabric, een tussenstap op Azure en een rechtstreekse overstap naar een andere provider. De tussenstap is alleen zinvol als de gemeenten de extra migratie- en beheerkosten kunnen verantwoorden. Beoordeel per scenario welke afhankelijkheden verdwijnen en welke blijven.

=== Fase 1: Fabric met zo min mogelijk Microsoft-specifieke code
<sec-migratie-fase-1>
- #strong[Inrichting:] beproef Delta Lake en open engines; documenteer Fabric-specifieke API's en configuratie.
- #strong[Afweging:] beperk leverancierspecifieke logica, maar beoordeel diensten zoals Purview op concrete dekking en migratiekosten.
- #strong[Resterende afhankelijkheden:] inventariseer opslagtoegang, identiteit, rechten, planning, BI, catalogus en beheer volgens #ref(<sec-migratiematrix>, supplement: [Hoofdstuk]).
- #strong[Besluit:] stel componentkeuzes pas vast na de pilots en een geslaagde exitproef.

=== Fase 2: open source stack op Azure
<sec-migratie-fase-2>
- #strong[Kandidaat:] beproef een open source stack zoals SRDP op AKS, met ADLS Gen2 als doelopslag.
- #strong[Beoogd hergebruik:] dataformaten, transformatielogica en tests. De proef moet aantonen wat zonder aanpassing meegaat.
- #strong[Te wijzigen:] verplaats data uit OneLake en richt planning, rechten, metadata en beheer opnieuw in waar nodig.
- #strong[Risico en kosten:] meet conversiewerk, gegevensoverdracht, tijdelijk dubbel draaien en structureel platformbeheer. Leg vast wie het cluster beheert.
- #strong[Besluit:] vergelijk de uitkomsten met blijven op Fabric en rechtstreeks overstappen naar een andere provider.

=== Fase 3: overstap naar een soevereine cloud service provider
<sec-migratie-fase-3>
- #strong[Kandidaat:] selecteer een Nederlandse of Europese provider op vooraf vastgestelde eisen voor zeggenschap, rechtsmacht en continuïteit.
- #strong[Beoogd hergebruik:] open formaten, transformatielogica en delen van de infrastructuurconfiguratie; toets dit opnieuw in de doelomgeving.
- #strong[Te wijzigen:] inventariseer opslag-API's, identiteit, netwerk, sleutelbeheer, monitoring en overige providergebonden voorzieningen.
- #strong[Risico en kosten:] onderzoek ondersteuning, onderaannemers, beheerrechten, gegevenslocaties en voorwaarden voor een volgende exit.
- #strong[Besluit:] accepteer een Europese vestigingsplaats niet als enig bewijs van soevereiniteit. Laat contractuele en technische eisen afzonderlijk toetsen.#footnote[Zie als kader voor verdere toetsing: Programmeringsraad Generieke Digitale Infrastructuur, #link("https://pgdi.nl/groups/view/7d10e3c4-540d-4b20-ac04-d4011a6a90dc/architectuurraad-en-architectuurwerkgroepen/files/e512fb49-e271-4980-8edb-9c740e970c00")[Overheidsbrede Soevereine clouddienst, Het Ontwerp, versie 0.9].]

#pagebreak()
=== Migratiematrix per platformonderdeel
<sec-migratiematrix>
Onderstaande matrix is een #strong[toetsplan], geen bevestiging van overdraagbaarheid. Vul deze voor elke kandidaatdoelomgeving in met een verantwoordelijke, bewijsstukken en kosten.

#table(
  columns: (25%, 25%, 25%, 25%),
  align: (auto,auto,auto,auto,),
  table.header([Onderdeel], [Beoogd hergebruik], [Te wijzigen of onderzoeken], [Vereist bewijs],),
  table.hline(),
  [Data en tabellen], [Gegevens, schema's en open formaten], [Bestanden, transactielogs, paden en shortcuts verplaatsen; formaatconversie afzonderlijk afwegen], [Lezen, schrijven en benodigde historie zonder OneLake; gecontroleerde rijenaantallen en inhoud],
  [Transformaties], [Python-/SQL-logica en tests], [Fabric-API's, opslagtoegang en bibliotheekversies], [Gelijkwaardige resultaten op dezelfde invoer, met verklaarde verschillen],
  [Planning en herstel], [Afhankelijkheden en uitvoerafspraken], [Schedules, triggers, herstart en foutafhandeling opnieuw inrichten], [Succesvolle planning en herstel na een bewust veroorzaakte fout],
  [Identiteit, rechten en geheimenbeheer], [Rollen en toegangsbeleid], [Accounts, groepen, machtigingen, sleutels en secrets opnieuw inrichten], [Toegestaan én geweigerd gebruik testen; geheimen vervangen zonder codewijziging],
  [Catalogus en lineage], [Definities, eigenaarschap en benodigde historie], [Metadata exporteren; datasetidentificaties en koppelingen herstellen], [Geselecteerde datasets en kolomafhankelijkheden terugvinden vóór en na migratie],
  [BI-modellen en rapportages], [Metriekdefinities en resultaatcontroles], [Verbindingen, modelonderdelen, rapportages en toegangsregels], [Gelijke uitkomsten en toegangsbeperkingen bij dezelfde invoer en rollen],
  [API's en afnemers], [Gepubliceerde contracten en datamodellen], [Hosting, authenticatie en backendverbindingen], [Bestaande afnemers doorlopen dezelfde contracttests, inclusief filters en paginering],
  [Monitoring en infrastructuur], [Configuratie, signaleringsregels en beheerafspraken], [Netwerk, volumes, certificaten, logging en back-ups], [Herhaalbare installatie, werkende signalering en geslaagde hersteltest],
)
#strong[Kostenregistratie.] Noteer per rij aanpassings- en testuren, gegevensvolume, tarieven voor overdracht en kosten van tijdelijk dubbel draaien. Registreer ook structurele kosten voor capaciteit, licenties, ondersteuning en beheer. Rapporteer gemeten kosten apart van ramingen en vermeld aannames, datum en onzekerheden. Zonder deze gegevens is de totale migratieprijs onbekend #NormalTok("[TODO: kosten per onderdeel vaststellen]");.

=== Exitproef en acceptatiecriteria
<sec-exittoets>
Wij adviseren een exitproef met een representatieve dataketen, inclusief bronontsluiting, transformaties, afnemers en toegangsbeheer.

+ #strong[Leg vooraf vast:] doelomgeving, dataset, benodigde historie, workloads, versies en verwachte resultaten. Stel grenzen vast voor kosten, doorlooptijd, uitval en toegestaan dataverlies #NormalTok("[TODO: grenswaarden en verantwoordelijken vaststellen]");.
+ #strong[Meet de uitgangssituatie:] uitvoeringstijd, opstarttijd, CU-seconden, foutafhandeling en beheerinspanning op Fabric. Bewaar configuraties, testcode en meetbestanden.
+ #strong[Voer de migratie uit:] registreer alle aanpassingen volgens #ref(<sec-migratiematrix>, supplement: [Hoofdstuk]). Test eerst een overstap met behoud van het tabelformaat; meet eventuele formaatconversie afzonderlijk.
+ #strong[Bewijs zelfstandigheid:] blokkeer vanuit de doelomgeving de toegang tot Fabric en OneLake. Gebruik toegestane testdata en controleer dat geen shortcut of API-aanroep de bronomgeving nodig heeft.
+ #strong[Toets werking:] controleer resultaten, nieuwe schrijfbewerkingen, planning, herstel, rechten, lineage en afnemers. Controleer voor fase 3 ook resterende Azure-afhankelijkheden.
+ #strong[Beoordeel de uitkomst:] vergelijk de metingen met de vooraf vastgestelde grenzen. Leg afwijkingen, resterende risico's en een geteste terugvalprocedure vast.

#strong[Besluitcriterium.] Stel de inrichting of overstap pas vast wanneer de vereiste controles slagen en de kosten binnen de afgesproken grenzen vallen. Documenteer eventuele geaccepteerde uitzonderingen met verantwoordelijke en hersteltermijn. Er is nog geen uitgevoerde exitproef beschikbaar in het bronmateriaal (zie #ref(<sec-pilots>, supplement: [Hoofdstuk])).

#pagebreak()
= Appendices
<sec-pilots>
== Status en bewijs van de pilots
<sec-pilotstatus>
Deze bijlage onderscheidt #strong[gerapporteerde beproevingen], #strong[lopende pilots] en #strong[voorgestelde pilots]. Het werksessieverslag bevat observaties en enkele meetwaarden, maar geen volledige reproduceerbare meetopzet. De afwegingstabel bevat vooral onderzoeksvragen.#footnote[Bronnen: #NormalTok("Bevindingen Exit Strategie Fabric.md");, onderdelen 'Aanleiding', 'Bevindingen' en 'Vervolgstappen'\; #NormalTok("afweging_exit_strategie_fabric.xlsx");, bladen 'Opzet' en 'Uitwerking'. Het werksessieverslag vermeldt geen testdatum.]

#table(
  columns: (33.33%, 33.33%, 33.33%),
  align: (auto,auto,auto,),
  table.header([Onderwerp], [Aantoonbare status], [Betekenis voor het advies],),
  table.hline(),
  [DuckDB, polars en geodata], [Beproeving gerapporteerd; beperkte meetgegevens], [Aanleiding voor vervolgtests, geen algemene prestatie- of kostenclaim],
  [Airflow op Fabric], [Beproeving gerapporteerd; geen onderbouwde CU-meting], [Inrichtings- en beheerervaringen beschikbaar; kosten nog te meten],
  [Delta Lake tegenover Iceberg], [Open onderzoeksvraag; vergelijkende pilot voorgesteld], [Minder configuratie voor Delta Lake niet aangetoond],
  [Notebooks, Hamilton en vergelijking met Airflow/dbt], [Pilot voorgesteld; lopende uitvoering niet bevestigd], [Voorkeursrichting, geen vastgesteld besluit],
  [OpenLineage en exitproef], [Voorgesteld; geen testresultaten aangetroffen], [Ketendekking en zelfstandige uitvoering nog aan te tonen],
)
Voor geen van de voorgestelde pilots is een lopende uitvoering bevestigd #NormalTok("[TODO: verifiëren of pilots inmiddels gestart zijn]");. Registreer bij iedere statuswijziging datum, verantwoordelijke, gebruikte versies en een verwijzing naar het bewijs.

== Gerapporteerde beproevingen
<sec-pilots-gerapporteerd>
=== Beproeving DuckDB
<sec-beproeving-duckdb>
Uit de werksessie blijkt dat DuckDB en de spatial-extensie in single-node Python op Fabric zijn beproefd. De deelnemers melden verschillen per bewerking; er is geen eenduidige winnaar.#footnote[Uit de werksessie: #NormalTok("Bevindingen Exit Strategie Fabric.md");, onderdelen 'Aanleiding', 'DuckDB en Polars' en 'DuckDB spatial extension'.]

- #strong[Spatial join:] bij 900.000 objecten vermeldt het verslag 5 seconden voor DuckDB en 7 seconden voor GeoPandas.
- #strong[Punt-in-polygoon:] het verslag vermeldt 74 voor DuckDB en 12 voor GeoPandas. De eenheid ontbreekt; deze waarden zijn geen bruikbare absolute tijdmeting.#footnote[Uit de werksessie: #NormalTok("Bevindingen Exit Strategie Fabric.md");, onderdeel 'DuckDB spatial extension', bevindingen en samenvatting. De waarden zijn overgenomen, niet opnieuw gemeten.]

#strong[Ontbrekend bewijs.] Testdatum, engineversies, hardwareconfiguratie, herhalingen en cachecondities ontbreken. Het verslag bevat geen DuckDB--Spark-CU-vergelijking. De resultaten bevestigen daarom niet de besparingsfactor uit de endjin-benchmark. Vul de meetopzet aan volgens #ref(<sec-beproeving-orchestratie>, supplement: [Hoofdstuk]).

=== Beproeving Airflow
<sec-beproeving-airflow>
Uit de werksessie komen zowel beheerervaringen als open vragen naar voren.#footnote[Uit de werksessie: #NormalTok("Bevindingen Exit Strategie Fabric.md");, onderdeel 'Apache Airflow', bevindingen en uitzoekpunten.]

- #strong[Gerapporteerd:] centraal overzicht van geslaagde en mislukte runs, en overzicht over meerdere pipelines.
- #strong[Aandachtspunten:] inrichting van service principals en security groups, hergebruik van configuratie en beheer van secrets.
- #strong[Onbevestigde kostenobservatie:] het verslag noemt 5 CU continu verbruik, zonder meetperiode, configuratie of meetmethode.

#strong[Ontbrekend bewijs.] De geteste Airflow-versie, meetdatum en meetbestanden ontbreken. Meet actief en inactief verbruik en toets pauzeren en hervatten. Het verslag bevat geen testresultaten voor Hamilton of een vergelijking van scheduling en herstelmogelijkheden.

#pagebreak()
== Voorgestelde pilots
<sec-pilots-voorgesteld>
Leg vooraf per pilot de acceptatiecriteria en vergelijking vast. Rapporteer daarna meetresultaten, beperkingen en besluit afzonderlijk. Gebruik voor migratiekosten en zelfstandige uitvoering #ref(<sec-migratiematrix>, supplement: [Hoofdstuk]) en #ref(<sec-exittoets>, supplement: [Hoofdstuk]).

=== Beproeving tabelformaat: Delta Lake en Apache Iceberg
<sec-beproeving-tabelformaat>
#strong[Doel.] Vergelijk beide tabelformaten op dezelfde dataset en leg vast welke configuratie en tabelkenmerken de gemeenten nodig hebben.

- Noteer testdatum, Fabric-omgeving, engineversies, bibliotheken en extensies.
- Vergelijk configuratiestappen, beheerhandelingen, schema-evolutie en de benodigde lees- en schrijfbewerkingen.
- Onderscheid native toegang van metadata-virtualisatie; controleer uitkomsten, historie en conversiebeperkingen.
- Test beide formaten buiten OneLake. Meet formaatconversie afzonderlijk van migratie met behoud van het formaat.

#strong[Besluit.] Bevestig of herzie de voorkeur voor Delta Lake op basis van de vastgelegde uitkomsten. De veronderstelling 'minder configuratie' blijft onbewezen totdat deze vergelijking beschikbaar is.

=== Beproeving compute, Airflow, Hamilton en scheduling
<sec-beproeving-orchestratie>
#strong[Doel.] Beproef Fabric Notebooks met scheduling, Hamilton en DuckDB/polars naast Airflow, dbt en DuckDB. Vergelijk daarnaast DuckDB/polars met Spark/PySpark voor dezelfde transformaties. Houd de enginevergelijking gescheiden van de orchestratievergelijking.

- Gebruik dezelfde datasets, bewerkingen en resultaatcontroles. Leg omvang, versies, configuratie, herhalingen en cachecondities vast.
- Meet uitvoeringstijd, opstarttijd, CU-seconden en geheugengebruik afzonderlijk. Meet ook verbruik tussen runs en gelijktijdige uitvoering.
- Vergelijk planning, monitoring, herstart na fouten, toegangsbeheer, ontwikkeltijd en beheerlast.
- Vertaal verbruik pas naar kosten met expliciete capaciteitstarieven en aannames over werkelijk bespaarde capaciteit.
- Voer de transformaties buiten Fabric uit en registreer wijzigingen aan code en configuratie.

#strong[Besluit.] Stel per workload de engine vast; beoordeel de orchestratiekeuze op de volledige keten. Generaliseer uitkomsten niet naar ongeteste workloads.

=== Beproeving data lineage
<sec-beproeving-lineage>
#strong[Doel.] Toets de benodigde ketendekking als onderdeel van de componentkeuze, niet pas na de definitieve keuze.

- Leg vooraf de verwachte dataset- en kolomafhankelijkheden vast voor een keten van bron tot afnemer.
- Vergelijk DuckDB/Hamilton met Spark/OpenLineage en beoordeel de beschikbare Purview-route. Verifieer ondersteuning door polars afzonderlijk.
- Controleer datasetidentificaties, kolomafhankelijkheden, mislukte runs en koppelingen naar BI en API's.
- Test export en hergebruik van benodigde historie. Meet ontbrekende schakels, aanvullende integratiewerkzaamheden en beheerlast.

#strong[Besluit.] Kies de inrichting op aantoonbare dekking en kosten. Leg ontbrekende ondersteuning vast als beperking, niet als verwachte productfunctie.

=== Experimenteren met AI-assisted coding
<experimenteren-met-ai-assisted-coding>
- Voor de bovengenoemde stack en open source componenten bestaan AI assistants die data engineers en BI-ontwikkelaars ondersteunen bij het ontwikkelen van data pipelines #NormalTok("[TODO: verifiëren]");.
- Aanbeveling: experimenteer met het opzetten van een standaard AI-assisted coding workflow, waarin de gemeenten kiezen voor
  - een modelprovider (b.v. GitHub Copilot of #link("https://aki.io")[AKI.IO]) #NormalTok("[TODO: verifiëren]"); en een model (b.v. Claude-, Qwen- of Kimi-modellen)
  - een agentic harness (b.v. GitHub CLI of OpenCode) #NormalTok("[TODO: verifiëren]");
  - een framework (b.v. Tara) #NormalTok("[TODO: verifiëren]");

Overweeg data engineers op te leiden in het werken met deze tools.
