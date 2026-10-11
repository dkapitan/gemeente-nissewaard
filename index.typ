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
  date: [19 juli 2026],
  lang: "nl",
  region: "NL",
  font: ("Mozilla Text",),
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
#set page(numbering: "1", number-align: right)
#outline(
    title: [Inhoudsopgave],
    depth: 2
)
#pagebreak()
#heading(level: 1, numbering: none)[Management samenvatting]
<management-samenvatting>
De gemeenten Hoeksche Waard, Nissewaard en Voorne aan Zee bouwen gezamenlijk aan een toekomstbestendig dataplatform op basis van Microsoft Fabric. Hoewel dit gedeelde fundament efficiëntie en kennisdeling stimuleert, dwingt de groeiende politiek-bestuurlijke noodzaak voor digitale soevereiniteit tot scherpe keuzes. Het creëert een strategisch spanningsveld: hoe benutten we de kracht en schaalbaarheid van Microsoft Fabric, zonder de regie over onze eigen data en infrastructuur structureel uit handen te geven?

Dit rapport presenteert een concrete routekaart om Microsoft Fabric zodanig in te richten dat #emph[vendor lock-in] wordt geminimaliseerd via een "exit-strategie #emph[by design]". Door bewuste architectuurkeuzes te maken, kunnen de gemeenten doorpakken met de implementatie zonder onnodige vertraging, terwijl zij autonoom en wendbaar blijven.

De voorgestelde open en gestandaardiseerde inrichting Microsoft Fabric kan worden gerealiseerd aan de hand van de volgende principes:

#heading(level: 3, outlined: false, numbering: none)[1. Kies radicaal voor open standaarden en programmeertalen]
<kies-radicaal-voor-open-standaarden-en-programmeertalen>
Standaardiseer op elk niveau van de architectuur op open technologieën. Sla tabulaire en ruimtelijke data op in open formaten (Apache Parquet en GeoParquet) en beheer deze met een open tabelformaat (Delta Lake). Voer datatransformaties uitsluitend uit in overdraagbare Python-code met open reken-engines zoals DuckDB en polars. Benchmarks laten bovendien zien dat Python-notebooks met DuckDB/polars niet alleen sneller zijn dan (py)Spark, maar ook slechts circa een achtste van de kosten met zich meebrengen. Vermijd leverancierspecifieke dialecten zoals T-SQL: dit voorkomt dat datalogica vast komt te zitten in gesloten Microsoft-systemen en garandeert dat code overdraagbaar blijft. Deze aanpak sluit aan bij de architectuur van Fabric OneLake, dat is gebaseerd op Apache Parquet en Delta Lake. Ook geodata past binnen dezelfde geharmoniseerde stack: DuckDB verwerkt via zijn #NormalTok("spatial");-extensie geospatiale data en GeoParquet, waardoor geen aparte, gesloten GIS-omgeving nodig is.

#pagebreak()
#heading(level: 3, outlined: false, numbering: none)[2. Evalueer de risico's van specifieke platformcomponenten]
<evalueer-de-risicos-van-specifieke-platformcomponenten>
Niet elk onderdeel van Fabric brengt dezelfde afhankelijkheidsrisico's met zich mee. Basisdiensten zoals Azure ADLS Gen2 fungeren als fundamentele opslag en zijn probleemloos te migreren naar vergelijkbare clouddiensten. Het gebruik van Microsoft-specifieke (premium) reken- en governance-componenten, zoals SQL Server-gebaseerde diensten en Purview, creëert daarentegen een hoge mate van #emph[lock-in]. Wees terughoudend met deze gesloten diensten om toekomstige migratiekosten laag te houden.

#heading(level: 3, outlined: false, numbering: none)[3. Kies open koppelvlakken voor consumptie en beheer van data]
<kies-open-koppelvlakken-voor-consumptie-en-beheer-van-data>
Ontsluit data naar afnemers via OData v4, een open standaard waarmee onder meer Power BI rechtstreeks kan koppelen --- zonder aparte Power BI data gateway --- en die data direct herbruikbaar maakt voor derden en opneembaar in een catalogus (via DCAT). Gebruik daarnaast OpenLineage als standaard voor data governance en metadata.

Bovenstaande principes en inrichtingskeuzes kunnen aan de hand van pilots worden beproefd en geevalueerd. Als eerste adviseren we de start van een pilot voor de orchestratie- en transformatielaag, volledig gebaseerd op open source. Gebruik hierbij Apache Airflow voor orchestratie, dbt voor het beheren van transformaties en semantiek en DuckDB als reken-engine. Deze componenten worden goed ondersteund binnen Microsoft Fabric, maar kunnen indien nodig net zo makkelijk daarbuiten of op een ander platform draaien. Zo wordt praktijkervaring opgedaan zonder definitieve afhankelijkheid te creëren. Vervolgens kunnen aanvullende componenten worden getest, waaronder DuckDB spatial en OpenLineage.

Door deze ontwerpprincipes vanaf dag één te omarmen kunnen de gemeenten Microsoft Fabric gebruiken terwijl ze de volledige regie behouden over hun data, hun code, en de vrijheid om in de toekomst autonoom van koers te wijzigen. Digitale soevereiniteit en voortvarende platformontwikkeling gaan op deze manier hand in hand.

#pagebreak()
= Inleiding
<inleiding>
== Een gedeeld datafundament voor drie gemeenten
<een-gedeeld-datafundament-voor-drie-gemeenten>
De gemeenten Hoeksche Waard, Nissewaard en Voorne aan Zee werken samen aan de implementatie van Microsoft Fabric als fundament voor hun gezamenlijk dataplatform. Deze technische inrichting wordt vanaf het begin gekoppeld aan de ontwikkeling van een gedeelde werkwijze, zodat:

- kennisdeling tussen gemeenten wordt gestimuleerd;
- data‑producten onderling uitwisselbaar zijn;
- teams vervangbaar en flexibel inzetbaar blijven.

Een belangrijk uitgangspunt in deze inrichting is het borgen van digitale soevereiniteit: het vermogen van gemeenten om autonoom regie te voeren over hun data, algoritmes, en technologische keuzes, zonder structurele afhankelijkheid van één leverancier of platform. Dit betekent dat we niet alleen kiezen voor wat nu werkt, maar ook vooruitdenken over wat nodig is om in de toekomst wendbaar en zelfstandig te blijven.

Daarom nemen we vanaf de start expliciet een exitstrategie mee in het ontwerpproces. Deze strategie biedt een onderbouwde routekaart waarmee we afhankelijkheidsrisico's (zoals vendor lock-in) beheersbaar houden. Dat is essentieel wanneer technologie verandert, wanneer licentiekosten sterk stijgen, of wanneer Microsoft zelf de strategie rond Fabric wijzigt.

We streven naar bewuste ontwerpkeuzes over welke technologische componenten we gebruiken. Is er een open source alternatief beschikbaar? Wat zijn de migratiekosten als we overstappen? Welke keuzes beperken overdraagbaarheid of hergebruik? Welke versterken juist samenwerking?

Het doel is om te komen tot een gedragen en vastgesteld document waarin deze ontwerpkeuzes, inclusief hun impact op migratie en beheer, expliciet worden vastgelegd. Waar mogelijk delen we de resultaten van dit traject met andere overheden via publicatie op het VNG-platform, zodat ook anderen kunnen profiteren van onze aanpak.

== Minimale afhankelijkheid van leveranciers #emph[by design]
<minimale-afhankelijkheid-van-leveranciers-by-design>
Het vroegtijdig ontwerpen van een exitstrategie biedt drie strategische voordelen: 

- #strong[Risicobeheersing:] grip op vendor lock-in en behoud van digitale soevereiniteit: we voorkomen ongewenste afhankelijkheid van één leverancier of gesloten platform.
- #strong[Bewuste ontwerpkeuzes:] directe afweging van technische voordelen versus toekomstige migratiekosten en herbruikbaarheid van componenten.
- #strong[Intergemeentelijke continuïteit:] stabiliteit en uitwisselbaarheid, óók als technologie verandert of gemeenten verschillende keuzes maken in hun doorontwikkeling.

Door ontwerpkeuzes te koppelen aan migratie-impact, blijft onze Fabric-implementatie zowel effectief als toekomstbestendig, en houden we ruimte om zelfstandig koers te blijven bepalen op onze data-infrastructuur.

== Vraagstelling
<vraagstelling>
Binnen Fabric moeten we keuzes maken over hoe we data ontsluiten, verwerken, opslaan en presenteren.   Deze keuzes verdelen we in twee categorieën:

+ #strong[Interoperabiliteit kritische keuzes:] keuzes die bepalen of gemeenten elkaars werk kunnen overnemen, tooling herkenbaar blijft, code en modellen overdraagbaar zijn, en teams uitwisselbaar kunnen werken. Deze keuzes raken direct aan herbruikbaarheid, uitwisselbaarheid en digitale soevereiniteit binnen en tussen gemeenten.
+ #strong[Keuzes die wél binnen Fabric gemaakt moeten worden, maar níet direct raken aan interoperabiliteit:] keuzes die vooral gaan over performance, beheer, kosten, teamvoorkeuren of functioneel gemak, en die geen gevolgen hebben voor samenwerking of overdraagbaarheid. Wel kunnen ze invloed hebben op toekomstig beheer of de mate waarin hergebruik platformonafhankelijk kan worden ingericht.

== Leeswijzer
<leeswijzer>
In #ref(<sec-lakehouse>, supplement: [Hoofdstuk]) beschrijven we een referentiearchitectuur van een dataplatform gebaseerd op de lakehouse architectuur. Hierin beschrijven we de verschillende componenten, leggen uit welke standaarden belangrijk zijn en hoe een referentie implementatie met open source componenten eruit ziet.

In #ref(<sec-fabric-lakehouse>, supplement: [Hoofdstuk]) beschrijven we hoe een lakehouse implementatie gebaseerd op Fabric eruit zit. De verschillende opties en keuzes worden toegelicht. Vervolgens wordt in #ref(<sec-discussie-aanbeveling>, supplement: [Hoofdstuk]) ingegaan welke opties de gemeenten hebben om Fabric zo te gebruiken dat het voldoende opties biedt om over tijd de transitie te maken naar data interoperabiliteit en digitale soevereiniteit.

#pagebreak()
= Een lakehouse referentiearchitectuur
<sec-lakehouse>
== De evolutie van data platformen
<de-evolutie-van-data-platformen>
De manier waarop organisaties hun data opslaan en analyseren heeft zich in de afgelopen decennia in drie duidelijke stappen ontwikkeld. Armbrust et al.~(2021) beschrijven deze ontwikkeling als een evolutie van drie generaties dataplatformen.#footnote[Armbrust et al.~(2021), #link("https://vldb.org/cidrdb/papers/2021/cidr2021_paper17.pdf")[The Lakehouse: A New Generation of Open Platforms that Unify Data Warehousing and Analytics].] Elke generatie loste een probleem van de vorige op, maar introduceerde daarbij ook weer nieuwe uitdagingen. Om de keuzes rond Microsoft Fabric goed te kunnen plaatsen, is het nuttig om deze ontwikkeling kort te schetsen.

De #strong[eerste generatie] --- het datawarehouse --- ontstond toen organisaties hun gegevens gestructureerd wilden ontsluiten voor rapportages en managementinformatie. Alle data werd volgens strikte regels opgeschoond en in één centrale, gesloten database geladen. Dat werkte uitstekend voor tabulaire data, maar werd al snel duur om op te schalen. Bovendien kon dit type systeem niet overweg met de sterk groeiende hoeveelheid ongestructureerde data, zoals vrije tekst, beeld en geluid.

De #strong[tweede generatie] voegde daarom een datalake toe: een goedkope, flexibele opslagplaats waar álle ruwe data --- gestructureerd én ongestructureerd --- terecht kon. Omdat zo'n datalake destijds echter minder betrouwbaar en minder snel was voor klassieke rapportages, bleef het oude datawarehouse daarnaast nodig. Organisaties hielden zo feitelijk twee systemen naast elkaar in de lucht. Dat maakte de architectuur complex en foutgevoelig: data moest voortdurend heen en weer worden gekopieerd, wat leidde tot verouderde gegevens, dubbele administratie en onduidelijkheid over welke versie nu de juiste was.

De #strong[derde generatie] --- het lakehouse --- combineert het beste van beide werelden in één platform. Door een slimme softwarelaag boven op de goedkope opslag van een datalake te leggen, krijgt dat datalake de betrouwbaarheid, snelheid en beheersbaarheid die voorheen alleen een datawarehouse bood. Er is geen apart, tweede systeem meer nodig: rapportages, data science en kunstmatige intelligentie werken allemaal rechtstreeks op dezelfde data, die is opgeslagen in open, niet-merkgebonden formaten. Juist die combinatie van eenvoud, lage kosten en open standaarden maakt de lakehouse-architectuur aantrekkelijk --- en vormt het uitgangspunt voor dit rapport.

Samengevat zien we dataplatformen evolueren van gesloten en monolithisch (eerste generatie), via flexibel maar gefragmenteerd (tweede generatie), naar een geïntegreerd en modulair platform gebaseerd op open standaarden (derde generatie: het lakehouse). In deze evolutie zien we dataplatformen evolueren van monolitsche, gesloten systemen (1e generatie) naar ontkoppeld maar gefragmenteerd (2e generatie), om uiteindelijk te convergeren naar een volledige modulaire platform gebaseerd op open standaarden (3e generatie lakehouse).

#box(image("images/generations-data-platforms.png"))

#pagebreak()
#block[
#callout(
body: 
[
- #strong[Architectuur:] Data uit operationele bronsystemen werd via rigide ETL-processen (Extract, Transform, Load) rechtstreeks in een gecentraliseerd, relationeel data warehouse geladen voor Business Intelligence (BI) en rapportages.
- #strong[Ontwerpprincipes:]
  - Sterke koppeling: Rekenkracht (compute) en opslag (storage) waren onlosmakelijk met elkaar verbonden, meestal op specifieke on-premises hardware.
  - Schema-on-write & Gesloten formaten: Data moest strikt gestructureerd zijn en in een propriëtair (gesloten) databaseformaat worden opgeslagen voordat het bruikbaar was.
- #strong[Beperkingen:] Zeer kostbaar om op te schalen bij grote hoeveelheden data. Daarnaast was deze architectuur ongeschikt voor ongestructureerde of semi-gestructureerde data (zoals video, audio en tekst), die juist exponentieel toenam.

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
#pagebreak()
#block[
#callout(
body: 
[
- #strong[Architectuur:] Om de kosten te drukken en ongestructureerde data op te vangen, introduceerde men het datalake (eerst Hadoop, later cloud opslag zoals AWS S3). Omdat datalakes destijds echter geen ACID-transacties boden en slecht presteerden op SQL, bleef een data warehouse noodzakelijk. Dit leidde tot een complexe 'twee-laagse' (two-tier) architectuur: alle ruwe data ging eerst naar het data lake, waarna een select deel via extra ETL-pipelines naar een downstream data warehouse (zoals Redshift of Snowflake) werd gekopieerd voor BI.
- #strong[Ontwerpprincipes:]
  - Ontkoppeling van compute en storage: Vooral in de cloud werd opslag gescheiden van de rekenkracht, wat flexibeler schalen mogelijk maakte.
  - Schema-on-read & Open formaten: Data werd in zijn ruwe vorm opgeslagen in open bestandsformaten (zoals Apache Parquet of ORC).
- #strong[Beperkingen:] Hoge complexiteit door dubbele administratie. Dit leidde vaak tot data staleness (verouderde data in het warehouse), betrouwbaarheidsproblemen bij het synchroon houden van beide systemen, en gefragmenteerde tooling (BI werkte op het warehouse, terwijl data science/machine learning direct op het onbetrouwbare data lake moest werken).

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
#pagebreak()
#block[
#callout(
body: 
[
- #strong[Architectuur:] De Lakehouse-architectuur elimineert de noodzaak voor een aparte data warehouse-laag bovenop het data lake. Het combineert de beheersbaarheid en SQL-prestaties van een data warehouse met de lage kosten en flexibiliteit van een data lake in één enkel platform.
- #strong[Ontwerpprincipes:]
  - Transactionele metadatalaag op open opslag: Door een open beheersoftwarelaag (zoals Delta Lake of Apache Iceberg) direct op goedkope cloud object storage te plaatsen, krijgt het data lake warehouse-functies zoals ACID-transacties, datagovernance, versiebeheer (time-travel) en schema-enforcement.
  - Direct-Access & Geünificeerd platform: Zowel traditionele BI (met uitstekende SQL-prestaties dankzij slimme caching en indexering) als geavanceerde data science en Machine Learning (ML) workloads grijpen rechtstreeks aan op dezelfde, open opslaglaag. Er zijn geen datakopieën of downstream warehouses meer nodig.
- #strong[Beperkingen:] Relatief nieuwe architectuur wat heeft geleid tot een explosie aan tools en technieken. Sinds een paar jaar is een 'stille revolutie' gaande, waarbij de lakehouse architectuur convergeert naar een set van open standaarden en open source componenten. Dit is het startpunt van dit rapport.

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
De lakehouse architectuur is op dit een veel gebruikte (3e generatie) architectuur voor het implementeren van een data & analyse platform om een breed scala aan databronnen, formaten en verwerkingen te ondersteunen, waardoor gebruikers hun data eenvoudig kunnen inladen, opslaan, verwerken en analyseren in een veilige digitale werkomgeving. Hoewel de lakehouse-oplossing veelvuldig wordt gebruikt, is er geen 'officiele' referentiearchitectur voor een lakehouse.

Schneider et al.~(2024)#footnote[#link("https://link.springer.com/article/10.1007/s42979-024-02737-0")[The Lakehouse: State of the Art on Concepts and Technologies].] bieden een uitgebreid overzicht van de lakehouse-architectuur. We vatten deze samen in de functionele kenmerken op het gebied van opslag & bestandsformaten, en ondersteuning van analytische workloads.

#block[
#callout(
body: 
[
+ #strong[Ontkoppelde rekenkracht (Compute) en opslag (Storage):] De architectuur moet verwerkingsclusters strikt isoleren van de persistente opslaglaag. Dit maakt onafhankelijke elastische schaling van CPU/geheugen voor tijdelijke (#emph[transient]) workloads mogelijk, zonder over-provisioning of betaling voor ongebruikte rekenkracht.
+ #strong[Schaalbaar, kostenefficiënt opslagplatform:] De opslaglaag moet gebaseerd zijn op zeer schaalbare, kosteneffectieve gedistribueerde bestandssystemen (bijv. HDFS) of cloud-native objectopslag (bijv. Amazon S3, Azure Blob Storage) die in staat zijn om heterogene data op petabyte-schaal te verwerken.
+ #strong[Open en gestandaardiseerde dataformaten:] Data moet worden opgeslagen in open, niet-merkgebonden bestandsformaten (bijv. Apache Parquet, Apache ORC, Apache Avro) om #emph[vendor lock-in] te voorkomen en naadloze toegang door diverse query-engines mogelijk te maken.
+ #strong[Tabulaire en kolomgebaseerde lay-outs:] Om analytische efficiëntie te garanderen, moet data worden gestructureerd in een opgedeelde (#emph[chunked]), kolomgebaseerde (#emph[columnar]) lay-out. Het moet ingebedde metadata bevatten (zoals min/max-statistieken per bestandsblok) om filter #emph[push-downs], vectorisatie en het overslaan van data (#emph[data skipping]) tijdens query-uitvoering te optimaliseren.

]
, 
title: 
[
Kenmerken opslag en bestandsformaten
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
#block[
#callout(
body: 
[
#block[
#set enum(numbering: "1.", start: 5)
+ #strong[Transactionele integriteit & ACID-garanties:] De architectuur moet ACID-eigenschappen (Atomiciteit, Consistentie, Isolatie, Duurzaamheid) afdwingen via een metadata-/transactiebeheerlaag. Dit voorkomt datacorruptie tijdens gelijktijdige lees- en schrijfbewerkingen en biedt stabiele relationele semantiek.
+ #strong[Schema-handhaving en -evolutie:] Het platform moet binnenkomende data bij het schrijven systematisch valideren tegen strikte tabelschema's om de datakwaliteit voor downstream Business Intelligence (BI) te garanderen. Tegelijkertijd moet het schema-evolutie ondersteunen (bijv. het toevoegen/hernoemen van kolommen) zonder dat volledige tabelherschrijvingen nodig zijn.
+ #strong[Toegankelijkheid voor multi-paradigma engines (SQL & programmatische API's):] #emph[Voor rapportage/OLAP:] Het systeem moet zeer geoptimaliseerde SQL-query-interfaces bieden om traditionele BI-tools en dashboards te bedienen met korte responstijden.#emph[Voor geavanceerde analyses (ML/Data Mining):] Het platform moet directe bestandstoegang toestaan en native programmatische Dataframe-API's (bijv. Spark, Python/Pandas, R) ondersteunen, zodat data scientists efficiënt machine learning-modellen kunnen trainen zonder serialisatie-knelpunten. |
+ #strong[Geünificeerde streaming- en batchverwerking:] het opslag- en tabelformaat moet hoogfrequente streaming-inserts met lage latentie (#emph[appends] en #emph[upserts]) kunnen verwerken, naast omvangrijke historische batch-updates, zonder lezers te blokkeren of prestaties te verminderen.
]

]
, 
title: 
[
Kenmerken ondersteuning voor analytische workloads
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
== Kwaliteitseisen
<kwaliteitseisen>
Naast bovengenoemde functionele kenmerken definieren we overkoepelende kwaliteitseisen waaraan een lakehouse moet voldoen. De kwaliteitseisen van een lakehouse richten zich op de vijf systemische uitdagingen die typerend zijn voor conventionele 2-laags (#emph[2-tier]) data-architecturen (waarbij een onafhankelijk datalake en datawarehouse parallel worden gedraaid).

- #strong[Architecturale eenvoud & onderhoudbaarheid]
  - #emph[Uitdaging:] Conventionele architecturen vereisen de parallelle werking van afzonderlijke, zeer complexe datalakes en bedrijfseigen (#emph[proprietary]) datawarehouses, wat leidt tot enorme complexiteit van de infrastructuur en hoge onderhoudskosten.
  - #emph[Eis:] Het platform moet opslag en metadatabeheer consolideren in een enkele architecturale laag. Het moet de noodzaak wegnemen om afzonderlijke polyglotte query-engines unions en infrastructuresilo's te onderhouden, waardoor het structurele risico-oppervlak voor software- en systeemfouten wordt verkleind.
- #strong[Total cost of ownership]
  - #emph[Uitdaging:] Het draaien van dubbele systemen leidt tot hoge operationele kosten---gedreven door redundante inzet van rekenkracht (#emph[compute]), licenties voor bedrijfseigen warehouse-engines en buitensporig resourceverbruik.
  - #emph[Eis:] Het systeem zal de totale eigendomskosten (TCO) optimaliseren door gebruik te maken van goedkope objectopslag voor alle fasen van de datalevenscyclus. De compute-infrastructuur moet tijdelijk (#emph[transient]) zijn en naar nul schalen wanneer er niet actief query's worden uitgevoerd.
- #strong[Prestatie-efficiëntie & verminderde latentie (Dataversheid)]
  - #emph[Uitdaging:] Analytische processen in 2-laags opstellingen zijn inherent traag omdat data moet wachten om te worden geëxtraheerd uit het datalake, getransformeerd en geladen in het datawarehouse voordat zakelijke gebruikers er query's op kunnen uitvoeren
  - #emph[Eis:] De end-to-end datalatentie (#emph[Time-to-Insight]) zal de verwerkingstijd minimaliseren door onmiddellijke query-uitvoering op data mogelijk te maken zodra deze binnenkomt in de open lakehouse-opslaglaag. Het systeem moet de noodzaak voor datatussenstappen (#emph[staging]) tussen platforms elimineren.
- #strong[Dataconsistentie & Single Source of Facts]
  - #emph[Uitdaging:] Het patroon van parallelle systemen dwingt tot de redundante opslag van meerdere kopieën van dezelfde dataset over beide platforms, wat onvermijdelijk leidt tot "data drift", synchronisatieproblemen en versieconflicten.
  - #emph[Eis:] De architectuur zal een #emph[Single Source of Facts] afdwingen. Alle workloads (BI, Streaming, AI) moeten naar exact dezelfde fysieke bestanden kijken, wat zorgt voor data-integriteit, strikte consistency en identieke queryresultaten, ongeacht de clientapplicatie.
- #strong[Databetrouwbaarheid & betrouwbaarheid van governance]
  - #emph[Uitdaging:] Het synchroniseren van data tussen een afzonderlijk lake en warehouse vereist het bouwen van complexe, kwetsbare ETL/ELT-pipelines. Deze pipelines zijn zeer foutgevoelig, waardoor de herkomst van data (#emph[data lineage]) onduidelijk wordt en dit resulteert in verouderde of onbetrouwbare statistieken.
  - #emph[Eis:] Het systeem zal datatransities abstraheren via uniforme tabelformaten (zoals Iceberg, Delta of Hudi) die zijn voorzien van ingebouwde #emph[time-travel], auditlogs en dataversionering. Centraal beveiligings- en governancebeleid moet rechtstreeks op de opslag-/tabellaag worden afgedwongen, waardoor foutmodi bij datasynchronisatie worden geëlimineerd en de nalevingstransparantie (#emph[compliance]) wordt gemaximaliseerd.

#pagebreak()
== Open standaarden
<open-standaarden>
Digitale soevereiniteit begint bij de taal en het formaat waarin data wordt vastgelegd en uitgewisseld. Zolang een organisatie afhankelijk is van de gesloten, merkgebonden formaten van één leverancier, is haar data feitelijk 'opgesloten': overstappen naar een andere partij betekent dan een kostbaar en risicovol migratietraject. Open standaarden draaien deze afhankelijkheid om. Een open standaard is een publiek gedocumenteerde, niet-merkgebonden afspraak over hoe data wordt opgeslagen, beschreven en getransporteerd. Doordat meerdere leveranciers en open source projecten diezelfde afspraak ondersteunen, kan dezelfde data door verschillende tools worden gelezen en bewerkt --- zonder dubbele kopieën en zonder vertaalslagen.

#link("https://www.data-landscape.com/")[data-landscape.com] geeft een overzicht van de belangrijkste talen en formaten die relevant zijn voor data geordend naar de functies #emph[definitie], #emph[opslag], #emph[verplaatsing], #emph[transformatie], #emph[vindbaarheid] en #emph[beheer]. Het illustreert de verschillende standaarden en componenten waaruit organisaties kunnen kiezen om hun 'data stack' te bepalen, namelijk de standaarden, formaten en protocollen #emph[rondom] die data. Juist die standaarden bepalen of data herbruikbaar, uitwisselbaar en overdraagbaar is. Voor de gemeenten zijn open standaarden daarmee geen technisch detail, maar de kern van de exitstrategie: ze maken het mogelijk om componenten te vervangen, teams uit te wisselen en op termijn zelfs van platform te wisselen, zonder de data zelf opnieuw te hoeven opbouwen.

Voor dit traject beperken we ons tot de open standaarden die relevant zijn voor de opslag en verwerking van tabulaire data binnen een lakehouse. We onderscheiden de volgende lagen en de daarbij relevante standaarden in de kantlijn:

- #strong[Query engine]#footnote[#link("https://datafusion.apache.org/")[Apache DataFusion], #link("https://spark.apache.org/")[Apache Spark], #link("https://duckdb.org/")[DuckDB] en #link("https://pola.rs")[polars].] --- de motor die de data daadwerkelijk bevraagt en bewerkt, hetzij met SQL-queries, hetzij met dataframe-bewerkingen. Voorbeelden van open engines zijn. De keuze van engine bepaalt in belangrijke hoe data engineers werken, als ook de performance en kosten.
- #strong[Catalogus- en tabelformaat]#footnote[#link("https://iceberg.apache.org/")[Apache Iceberg], #link("https://hudi.apache.org/")[Apache Hudi], #link("https://delta.io/")[Delta Lake], #link("https://ducklake.select")[DuckLake] en #link("https://lance.org/")[Lance].] --- de laag die losse bestanden logisch samenbrengt tot datasets en tabellen, en die functies als transacties, versiebeheer en schema-evolutie mogelijk maakt. Dit is de laag die het datalake 'warehouse-waardig' maakt (zie #ref(<sec-lakehouse>, supplement: [Hoofdstuk])).
- #strong[Bestandsformaat voor opslag]#footnote[#link("https://parquet.apache.org/")[Apache Parquet], #link("https://orc.apache.org/docs/")[Apache Orc] en #link("https://lance.org/")[Lance].] --- de manier waarop tabulaire data fysiek wordt gecodeerd en op schijf wordt weggeschreven.
- #strong[Geheugenformaat]#footnote[#link("https://arrow.apache.org/")[Apache Arrow].] --- de manier waarop data in het werkgeheugen (RAM) wordt georganiseerd tijdens verwerkingen zorgt ervoor dat verschillende engines data snel en zonder conversie kunnen uitwisselen.
- #strong[Database­connectiviteit]#footnote[#link("https://arrow.apache.org/adbc/current/index.html")[Arrow Database Connectivity (ADBC)].] --- de afspraak over hoe tabulaire data over een netwerk wordt getransporteerd tussen systemen.

Wat al deze standaarden gemeen hebben, is dat ze #emph[column-oriented] zijn: data wordt per kolom in plaats van per rij georganiseerd, wat analytische bewerkingen op grote datasets aanzienlijk versnelt. Doordat de lagen op elkaar aansluiten --- Parquet op schijf, Arrow in het geheugen, ADBC over het netwerk --- ontstaat een samenhangend, volledig open fundament waarop verschillende query-engines uitwisselbaar kunnen werken.

Het is goed om te vermelden dat verschillende leveranciers een centrale, geuniformeerde data governance laag boven op de open catalogus en tabel formaten. Databricks heeft hiervoor #link("https://www.unitycatalog.io/")[Unity catalog], Microsoft biedt dit met #link("https://learn.microsoft.com/en-us/fabric/onelake/onelake-overview")[OneLake]. Beiden ondersteunen Delta Lake en Apache Iceberg.

== Componenten van een lakehouse platform
<componenten-van-een-lakehouse-platform>
#box(image("images/srdp-component-view.png"))

Om de referentiearchitectuur concreet te maken, is het nuttig om te kijken naar een bestaande, volledig op open source gebaseerde referentie-implementatie: het #strong[Single Repo Data Platform (SRDP)].#footnote[SRDP -- Single Repo Data Platform, #link("https://docs.srdphub.com/")[documentatie] en #link("https://srdphub.com/")[projectsite]. SRDP is een open source referentieplatform waarin de hier beschreven componenten als samenhangende stack zijn uitgewerkt.] SRDP laat zien hoe de verschillende functies van een lakehouse-platform met open source componenten kunnen worden ingevuld en hoe die componenten samen één geheel vormen. We lichten de belangrijkste bouwstenen toe.

#strong[Identiteit en toegang.] Aan de voorkant van het platform staat een centrale voorziening voor authenticatie en autorisatie. In SRDP wordt hiervoor een identity provider (Zitadel) gecombineerd met een reverse proxy (Traefik) en een authenticatie-laag (OAuth2-Proxy). Elke gebruiker die een dienst benadert, wordt eerst via een gestandaardiseerd inlogprotocol (OIDC) geverifieerd. Dit borgt dat alleen geautoriseerde gebruikers toegang krijgen en dat toegangsbeleid centraal wordt beheerd --- een randvoorwaarde voor governance en compliance. In het geval van Fabric maken we gebruik van Microsoft Azure functionaliteit voor identiteit en toegang.

#strong[Orchestratie.] De kern van de dataverwerking wordt aangestuurd door een orchestrator, die bepaalt welke bewerkingen in welke volgorde en op welk moment worden uitgevoerd. SRDP gebruikt hiervoor #strong[Dagster], met een strikte scheiding tussen de gebruikerscode (de pipelines), de webinterface en de achtergrondprocessen die planningen en triggers afhandelen. Deze scheiding maakt het mogelijk om pipeline-code onafhankelijk te updaten en te isoleren. In het Fabric-traject kiezen we voor een vergelijkbare rol met Apache Airflow (zie #ref(<sec-fabric-orchestrator>, supplement: [Hoofdstuk])); de architectonische functie --- het betrouwbaar orchestreren van transformaties --- is dezelfde.

#strong[Transformatie en analyse.] Voor het bewerken, analyseren en modelleren van data gaat SRDP uit van Python-gebaseerde data pipeplines. Hierin komen de open reken-engines uit #ref(<sec-lakehouse>, supplement: [Hoofdstuk]) samen: transformaties worden in portable Python-code uitgevoerd met engines als DuckDB en polars, rechtstreeks op de open opslaglaag.

#strong[Rapportage en publicatie.] De resultaten van analyses worden ontsloten als rapporten en dashboards. SRDP gebruikt hiervoor #strong[Quarto], dat statische, goed reproduceerbare rapportagesites genereert (dit document is er zelf een voorbeeld van). Rapportage is daarmee een #emph[first-class] onderdeel van het platform en niet een losstaande, handmatige stap.

#strong[Gedeelde infrastructuur.] Onder deze componenten ligt een gedeelde basislaag: een relationele database (in SRDP PostgreSQL) voor de metadata en werkgegevens van de platformdiensten zelf, plus de opslag-, netwerk- en volumelagen waarop alles draait. Belangrijk is dat SRDP zowel lokaal (via Docker Compose) als in de cloud (via Kubernetes/Helm) op dezelfde logische wijze draait.#footnote[Zie de hoofdstukken #link("https://docs.srdphub.com/03-architecture/")[Architecture & Conventions] en #link("https://docs.srdphub.com/04-usage/")[Usage & Verification] van de SRDP-documentatie voor de volledige service-topologie en het gebruik.] Dat onderstreept een belangrijk principe: doordat de componenten op open standaarden en containers zijn gebaseerd, is het platform niet gebonden aan één specifieke omgeving en kan het worden verplaatst.

Samengevat bestaat een lakehouse-platform dus uit een aantal duidelijk afgebakende, uitwisselbare bouwstenen: identiteit en toegang, orchestratie, transformatie/analyse, rapportage en gedeelde infrastructuur. In #ref(<sec-fabric-lakehouse>, supplement: [Hoofdstuk]) laten we zien hoe elk van deze functies binnen Microsoft Fabric kan worden ingevuld, met steeds de vraag welke invulling de gemeenten het meest onafhankelijk en overdraagbaar houdt.

#pagebreak()
= Een lakehouse gebaseerd op Fabric
<sec-fabric-lakehouse>
In dit hoofdstuk vertalen we de referentiearchitectuur uit #ref(<sec-lakehouse>, supplement: [Hoofdstuk]) naar een concrete invulling met Microsoft Fabric. Voor elk van de kerncomponenten --- opslag, tabel- en catalogusformaat, compute, orchestratie en lineage --- beschrijven we welke keuzes de gemeenten kunnen maken om Fabric zo in te richten dat het maximaal aansluit op open standaarden. De rode draad is dat Fabric, mits bewust ingericht, in grote mate leverancieronafhankelijk te gebruiken is: door te bouwen op OneLake met open bestands- en tabelformaten en door transformaties in portable Python-code uit te voeren, houden de gemeenten de deur naar migratie en digitale soevereiniteit open.

== Lakehouse: opslag, formaten en compute
<sec-fabric-lakehouse-compute>
De opslaglaag van Fabric is opgebouwd rond #strong[OneLake], een organisatiebrede lakehouse die technisch gebaseerd is op Azure Data Lake Storage (ADLS) Gen2.#footnote[Endjin, #link("https://endjin.com/blog/what-is-onelake")[What is OneLake?]] OneLake is daarmee in feite S3-compatibele objectopslag met een governance-laag eromheen. Data wordt in OneLake standaard opgeslagen in het open #strong[Apache Parquet]-bestandsformaat, gecombineerd met #strong[Delta Lake] als tabel- en catalogusformaat. Beide zijn open standaarden (zie #ref(<sec-lakehouse>, supplement: [Hoofdstuk])), waardoor de opgeslagen data direct toegankelijk is voor een breed scala aan query-engines en niet opgesloten raakt in een propriëtair formaat.

Dit betekent dat de inrichting van het lakehouse zelf relatief eenvoudig leverancieronafhankelijk te maken is:

- #strong[Open bestands- en tabelformaat by default.] Door Parquet in combinatie met Delta Lake te gebruiken, voldoen we aan de kenmerken voor open, gestandaardiseerde dataformaten en behouden we ACID-garanties, schema-evolutie en #emph[time-travel].
- #strong[Migratie naar een ander open formaat is haalbaar.] Op termijn overstappen naar bijvoorbeeld #strong[Apache Iceberg] is relatief eenvoudig; er bestaan reeds tools en conversieroutes hiervoor, en zowel OneLake als concurrerende platformen ondersteunen zowel Delta Lake als Iceberg.
- #strong[Open compute-engines zijn standaard beschikbaar.] In de #strong[Python notebooks] van Fabric zijn #strong[DuckDB] en #strong[polars] by default beschikbaar. Deze single-node engines zijn geschikt voor transformaties en modellering.

Voor de compute-laag is de belangrijkste keuze die tussen de Fabric-native, licentiegebonden opties (Spark, T-SQL/Warehouse) en open, portable Python-code. De benchmarkstudie van endjin laat zien dat Python notebooks met DuckDB/polars niet alleen #strong[sneller] zijn dan (py)Spark, maar ook slechts #strong[circa een achtste van de kosten] met zich meebrengen voor vergelijkbare workloads.#footnote[Endjin, #link("https://endjin.com/blog/fabric-performance-benchmarking-spark-versus-python-notebooks")[Fabric performance benchmarking: Spark versus Python notebooks]\; #link("https://endjin.com/blog/polars-workloads-on-microsoft-fabric")[Polars workloads on Microsoft Fabric].]

#strong[Aanbeveling.] Gebruik voor de #emph[transform]- en #emph[model]-lagen, en ook voor de #emph[metrics]-laag, bij voorkeur Python notebooks met DuckDB en/of polars. De code is daarmee maximaal portable (draait ook buiten Fabric), sluit aan op open standaarden en is bovendien aanzienlijk goedkoper dan de Spark- of T-SQL-alternatieven.#footnote[Uit werksessie: transformaties op single node met een Python-kernel lijken de beste optie. De keuze tussen DuckDB, Ibis en polars kan per use case worden gemaakt; DuckDB is sterk voor SQL-georiënteerde transformaties, polars voor dataframe-bewerkingen.]

== Orchestrator
<sec-fabric-orchestrator>
Voor de orchestratie van pipelines adviseren we #strong[Apache Airflow], dat als managed dienst ('Apache Airflow jobs') binnen Fabric Data Factory beschikbaar is.#footnote[Microsoft Learn, #link("https://learn.microsoft.com/en-us/fabric/data-factory/apache-airflow-jobs-concepts")[Apache Airflow jobs concepts]\; Ateko, #link("https://ateko.com/en/blog/from-pipelines-to-power-orchestrating-enterprise-data-with-apache-airflow-and-microsoft-fabric")[From pipelines to power: orchestrating enterprise data with Apache Airflow and Microsoft Fabric].] Airflow is een breed gedragen open source standaard voor workflow-orchestratie en voorkomt afhankelijkheid van de Microsoft-specifieke Fabric Data Factory-pipelines.

Microsoft biedt bovendien uitgebreide documentatie voor de combinatie van #strong[Airflow met dbt op Fabric].#footnote[Microsoft Learn, #link("https://learn.microsoft.com/en-us/fabric/data-factory/apache-airflow-jobs-dbt-fabric")[Transform data using dbt with Apache Airflow jobs].] Dit is aantrekkelijk omdat #strong[dbt] een de-facto standaard is voor het beheersbaar en versiebeheerd inrichten van transformaties, en omdat dbt #strong[DuckDB] als database-engine ondersteunt. Daarmee sluit de orchestratielaag naadloos aan op de compute-keuze uit #ref(<sec-fabric-lakehouse-compute>, supplement: [Hoofdstuk]): Airflow orchestreert, dbt structureert de transformaties, en DuckDB voert ze uit --- alle drie open source.

Een alternatief dat is overwogen is #strong[Dagster] op Azure.#footnote[Zie #link("https://dagster.io/vs/dagster-vs-azure-data-factory")[Dagster vs.~Azure Data Factory]. Dagster kan prima op Azure draaien, maar de integratie met Fabric-'items' lijkt ingewikkeld. Op Fabric zelf zijn Airflow (nog versie 2.10, nog niet de 3.0 die assets/DAG's uitgebreider ondersteunt) en dbt Fusion beschikbaar. Let op de ontwikkelingen rond open sourcing van dbt: zie #link("https://docs.getdbt.com/blog/dbt-core-v2-is-here")[dbt Core v2 / Fusion], waarbij Fusion niet open source is en dbt Core open source blijft.] Gezien de directe ondersteuning en documentatie van Airflow op Fabric gaat onze voorkeur uit naar Airflow.

== OData als standaard koppelvlak
<sec-fabric-odata>
Voor het ontsluiten van data naar afnemers --- zowel intern (bijvoorbeeld Power BI) als extern (derde partijen) --- adviseren we #strong[OData v4] als standaard koppelvlak. OData (Open Data Protocol) is een door OASIS en ISO/IEC gestandaardiseerd, open protocol voor het bouwen en gebruiken van REST-API's op data.#footnote[#link("https://www.odata.org/")[OData v4] is een OASIS- en ISO/IEC-goedgekeurde open standaard voor RESTful data-API's; zie de #link("https://www.odata.org/documentation/")[documentatie].] Het definieert op een uniforme, leverancieronafhankelijke manier hoe data wordt opgevraagd, gefilterd, gepagineerd en van metadata voorzien.

Het gebruik van OData als standaard heeft drie belangrijke voordelen:

- #strong[Directe koppeling met Power BI zonder gateway.] Power BI heeft een native OData-connector. Doordat een OData-endpoint een gestandaardiseerde, over HTTP benaderbare REST-API is, kan Power BI hier rechtstreeks mee koppelen. Dit betekent dat er #strong[geen Power BI (on-premises) data gateway] nodig is: de datastroom loopt via het open protocol in plaats van via een leverancier-specifieke tussenlaag, wat de architectuur eenvoudiger en beter overdraagbaar maakt.
- #strong[Direct herbruikbaar door derden.] Omdat OData een open, breed ondersteunde standaard is, is data die via OData wordt ontsloten meteen bruikbaar door andere applicaties en overheden, zonder maatwerkkoppelingen.
- #strong[Aansluiting op datacatalogus.] Een OData-service beschrijft zichzelf via een #NormalTok("$metadata");-document. Deze metadata kan worden gebruikt om datasets via #strong[DCAT] in een catalogus op te nemen, wat de vindbaarheid en governance ten goede komt.

Door OData als standaard koppelvlak te hanteren, ontkoppelen we de #emph[consumptie] van data van de onderliggende opslag- en verwerkingskeuzes: afnemers zien een stabiel, open contract, ongeacht welke engine of welk platform er achter draait.

== Geodata met GeoParquet en DuckDB spatial
<sec-fabric-geodata>
Een belangrijk aandachtspunt voor gemeenten is de verwerking van #strong[geografische data]. Idealiter passen geodata binnen dezelfde geharmoniseerde, open stack als de overige tabulaire data, zodat er geen aparte, gespecialiseerde omgeving nodig is.

Dat is mogelijk. #strong[DuckDB] beschikt over een #strong[#NormalTok("spatial");-extensie] die geospatiale dataverwerking rechtstreeks in de engine ondersteunt.#footnote[DuckDB, #link("https://duckdb.org/docs/stable/core_extensions/spatial/overview.html")[Spatial Extension]\; zie ook de introductie in de #link("https://duckdb.org/2023/04/28/spatial.html")[blogpost].] Deze extensie voegt een #NormalTok("GEOMETRY");-datatype en een uitgebreide set ruimtelijke functies (#NormalTok("ST_*");) toe, en biedt via GDAL-integratie ondersteuning voor het lezen en schrijven van tientallen geo-formaten. Belangrijk voor ons uitgangspunt van open standaarden: DuckDB ondersteunt hiermee ook #strong[GeoParquet], de open standaard voor het opslaan van geodata in het Parquet-bestandsformaat.

Dit betekent dat geodata volgens exact dezelfde principes kan worden ingericht als de rest van het lakehouse (zie #ref(<sec-lakehouse>, supplement: [Hoofdstuk]) en #ref(<sec-fabric-lakehouse-compute>, supplement: [Hoofdstuk])):

- #strong[Opslag] in #strong[GeoParquet] --- een open, kolomgeoriënteerd formaat, consistent met de Parquet-keuze voor overige data.
- #strong[Verwerking] met dezelfde #strong[DuckDB]-engine in Python notebooks, inclusief ruimtelijke bewerkingen, in plaats van een aparte GIS-toolchain.

Zo kan een #strong[geharmoniseerde stack] --- Python notebooks met DuckDB op open (Geo)Parquet --- zowel de gewone tabulaire transformaties als de geospatiale bewerkingen afhandelen. Dit vermindert complexiteit, houdt de code portable en voorkomt afhankelijkheid van een gespecialiseerd, gesloten geo-platform.#footnote[Aandachtspunt voor de pilot: verifiëren of GeoParquet-bestanden op OneLake goed samenwerken met de DuckDB #NormalTok("spatial");-extensie binnen Fabric Python notebooks.]

== OpenLineage als standaard voor data governance
<sec-fabric-openlineage>
Data lineage --- het inzichtelijk maken van de herkomst en transformatie van data door de hele keten heen --- is een belangrijke kwaliteitseis voor een lakehouse (zie #ref(<sec-lakehouse>, supplement: [Hoofdstuk])). We streven naar #strong[OpenLineage] als open standaard, zodat lineage niet afhankelijk wordt van één leverancier en waar mogelijk op #emph[column-level] inzichtelijk is.

Een belangrijke bevinding is dat de Fabric-native governance-oplossing, #strong[Microsoft Purview], géén OpenLineage gebruikt maar een andere engine (Apache Atlas).#footnote[Raki Rahman, #link("https://www.rakirahman.me/openlineage-to-delta/")[OpenLineage to Delta].] Dat maakt Purview minder geschikt als we vasthouden aan open standaarden. OpenLineage wordt binnen Fabric wél native ondersteund wanneer we #strong[Fabric Spark] gebruiken --- maar juist die keuze willen we vermijden op grond van de compute-afwegingen in #ref(<sec-fabric-lakehouse-compute>, supplement: [Hoofdstuk]) (kosten, portabiliteit).

Als we zoeken naar OpenLineage-compatibele componenten die aansluiten op onze voorkeurskeuze (Python notebooks met DuckDB/polars, georchestreerd met Airflow en dbt), dan komen we uit op:

- #strong[DuckDB] --- via de #strong[#NormalTok("duck_lineage");]-extensie.#footnote[Ilum, #link("https://ilum.cloud/blog/data-lineage-in-duckdb-how-duck_lineage-tracks-every-query/")[Data lineage in DuckDB: how duck\_lineage tracks every query].] Bij gebruik in een Python notebook kan hiermee in principe OpenLineage worden gegenereerd en verzameld. Belangrijk voordeel: dit ondersteunt #strong[column-level lineage].
- #strong[polars] --- lineage-ondersteuning is nog in ontwikkeling en vooralsnog beperkt tot #strong[table-level lineage]. De verwachting is dat column-level lineage alleen in polars cloud beschikbaar komt.
- #strong[Apache Airflow] --- heeft een #link("https://airflow.apache.org/docs/apache-airflow-providers-openlineage/stable/index.html")[OpenLineage provider] die lineage op orchestratieniveau vastlegt.
- #strong[dbt] --- heeft een #link("https://openlineage.io/docs/integrations/dbt/")[OpenLineage-integratie] die lineage uit de modeldefinities afleidt.

#strong[Conclusie.] Juist door voor DuckDB en polars te kiezen houden we maximaal opties open voor OpenLineage. Los van de keuze voor een orchestrator kunnen we bijvoorbeeld een eigen instance van #strong[#link("https://marquezproject.ai")[Marquez]] draaien --- de referentie-implementatie van OpenLineage --- om de lineage via een UI over de hele keten inzichtelijk te maken.

#pagebreak()
= Discussie en aanbevelingen
<sec-discussie-aanbeveling>
== Een open en gestandaardiseerde inrichting van Fabric
<een-open-en-gestandaardiseerde-inrichting-van-fabric>
Op basis van de bovenstaande analyse komen we tot drie samenhangende conclusies over hoe Fabric maximaal op open standaarden kan worden ingericht:

+ #strong[Het lakehouse is relatief eenvoudig leverancieronafhankelijk in te richten.] OneLake met Parquet + Delta Lake, gecombineerd met open compute-engines (DuckDB, polars) in Python notebooks, levert een portable, kostenefficiënte en performante basis. Migratie naar een ander open formaat (zoals Iceberg) blijft daarmee haalbaar (zie #ref(<sec-fabric-lakehouse-compute>, supplement: [Hoofdstuk])).
+ #strong[Met DuckDB en polars houden we maximaal opties open voor OpenLineage.] In tegenstelling tot Purview (Atlas) of Fabric Spark, sluiten deze componenten aan op de open OpenLineage-standaard, met --- via #NormalTok("duck_lineage"); --- zelfs column-level lineage. Een eigen Marquez-instance maakt de lineage over de keten inzichtelijk (zie #ref(<sec-fabric-openlineage>, supplement: [Hoofdstuk])).
+ #strong[De orchestratie- en transformatielaag sluit hierop aan met Airflow en dbt], beide open source, beide met OpenLineage-integratie en beide ondersteund op Fabric, waarbij dbt DuckDB als engine kan gebruiken (zie #ref(<sec-fabric-orchestrator>, supplement: [Hoofdstuk])).

#strong[Aanbeveling 1.] Voer een #strong[pilot] uit met de combinatie #strong[Apache Airflow + dbt + DuckDB], zowel voor de "transform + model"-lagen als voor de metrics-laag (met dbt). Deze pilot toetst in de praktijk of deze open source stack op Fabric aan de verwachtingen voldoet qua performance, kosten, portabiliteit en lineage, en levert de gemeenten concrete ervaring op waarmee de definitieve inrichtingskeuzes kunnen worden onderbouwd.

#strong[Aanbeveling 2.] Indien data lineage een hoge prioriteit heeft, kan aansluitend aan aanbeveling 1 de OpenLineage stack geproeft worden. Het gaat hierbij om het testen van de OpenLineage integratie van Airflow en DuckDB.

== Experimenteren met AI-assisted coding
<experimenteren-met-ai-assisted-coding>
- Bovengenoemde stack en open source componenten zijn volwassen, zodanig dat er goede AI assistants zijn die data engineers en BI ontwikkelaar kunnen ondersteunen met het ontwikkelen van data pipelines.
- Aanbeveling: experimenteer met de opzetten van een standaard AI-assisted coding workflow, waarin wordt gekozen voor
  - een modelprovider (b.v. GitHub copilot of #link("https://aki.io")[AKI.IO] en een model (Claude Sonet 4.8, Qwen, Kimi etc.)
  - een agentic harness (b.v. GitHub CLI of OpenCode)
  - een framework (b.v. Tara)

Overweeg het opleiden van data engineers om te leren werken met deze nieuwe tools.
