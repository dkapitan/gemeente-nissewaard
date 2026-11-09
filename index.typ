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
  subtitle: [Inrichtingskeuzes Microsoft Fabric],
  authors: (
    ( name: [Daniel Kapitan],
      affiliation: [],
      email: [] ),
    ( name: [Tim van der Pol],
      affiliation: [],
      email: [] ),
    ( name: [Daan Blinde],
      affiliation: [],
      email: [] ),
    ),
  date: [22 oktober 2026],
  lang: "nl",
  region: "NL",
  font: ("Mozilla Text",),
  fontsize: 1em,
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
#set text(size: 10pt)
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
#heading(level: 1, numbering: none)[Voorwoord]
<voorwoord>
Digitale soevereiniteit is binnen Nederland en Europa in het afgelopen decennium steeds prominenter op de politiek-bestuurlijke agenda gekomen. Mede gedreven door de onthullingen van Edward Snowden in 2013, schreven de regeringsleiders van Duitsland, Denemarken, Estland en Letland in 2021 een brief aan de voorzitter van de Europese Commissie, Ursula von der Leyen, om "… de Europese Digitale Soevereiniteit versneld te verwezenlijken."

In de afgelopen paar jaar is de urgentie van soevereiniteit aanmerkelijk gestegen. Het afsluiten van de e-mailadressen van medewerkers van het Internationaal Strafhof, het beperken van de bandbreedte van Starlink voor Oekraïne, de voorgenomen overname van DigiD door een Amerikaans bedrijf: wat voorheen allicht nog als een 'luxe' werd gezien, is met deze voorvallen bittere noodzaak geworden voor Nederland en Europa.

Wij hebben dit onderzoek uitgevoerd in een periode waarop flink werd gedebateerd en geopinieerd over dit onderwerp. We hebben bewust niet voor een grootse en meeslepende aanpak gekozen, maar klein en fijn. Samen met drie vooruitstrevende Zuid-Hollandse gemeenten hebben we gekeken hoe we, binnen ons vakgebied van data science & engineering, op een pragmatische manier kunnen toewerken naar digitale soevereiniteit. Binnen de deelnemende gemeenten wordt Microsoft Fabric geïmplementeerd en daar zit gelijk de spanning tussen snel aan de slag kunnen gaan versus duurzaamheid op de langere termijn. Gemotiveerd om beiden zoveel als mogelijk samen te laten gaan bij de inrichting van het platform, zijn we praktisch aan de slag gegaan. We hebben de ruimte genomen om te experimenteren met alternatieve open source technieken. Met de nodige creativiteit en plezier kwamen we al doende tot de conclusie dat er veel te kiezen is en dat er een realistisch groeipad mogelijk is naar minder afhankelijkheid van Microsoft Fabric als dataplatform en analyse-omgeving.

Wij hebben dit rapport zo objectief en feitelijk mogelijk opgesteld, zodat een 'eerlijke' vergelijking tussen Microsoft Fabric vs de open source stack wordt gemaakt. Wanneer ons bureauonderzoek en experimenten duidelijk uitsluitsel gaven, hebben wij de conclusies en aanbevelingen relatief stellig geformuleerd. In het geval dat de resultaten minder duidelijk voor of tegen een bepaalde keuze waren, zijn we voorzichtiger met onze conclusies en doen wij suggesties voor nader onderzoek.

Door dit rapport te publiceren hopen wij een bijdrage te leveren aan het soevereiniteitsdebat, inclusief een concreet handelingsperspectief voor gemeenten en andere instellingen die de digitale onafhankelijkheid van hun dataplatform onder de loep willen nemen.

Rotterdam, 22 oktober 2026.

Daniel Kapitan \
Tim van der Pol \
Daan Blinde

#pagebreak()
#heading(level: 1, numbering: none)[Managementsamenvatting]
<managementsamenvatting>
De gemeenten Hoeksche Waard, Nissewaard en Voorne aan Zee bouwen samen een dataplatform op basis van Microsoft Fabric. Dit gedeelde fundament bevordert efficiëntie en kennisdeling. Tegelijk vraagt de groeiende politiek-bestuurlijke noodzaak voor digitale soevereiniteit om expliciete keuzes. Dat levert een spanningsveld op: hoe benutten de gemeenten de schaalbaarheid van Microsoft Fabric, zonder de regie over hun data en infrastructuur structureel uit handen te geven?

Dit rapport presenteert een routekaart om leveranciersafhankelijkheid te beperken via een #emph[soevereniteit by design]. De voorgestelde inrichting beoogt hergebruik van data, code en modellen bij een toekomstig vertrek uit Fabric. Dit kan worden gerealiseerd door de volgende principes te hanteren bij de inrichting van Microsoft Fabric.

#heading(level: 3, outlined: false, numbering: none)[Meetbare voordelen en continue toetsing]
<meetbare-voordelen-en-continue-toetsing>
De voorgestelde inrichtingskeuzes zijn gericht op het realiseren van vier voordelen:

+ #strong[Overdraagbaarheid en continuïteit.] Door te werken met open data engineering tools en open data formaten blijven data, code en modellen buiten Fabric bruikbaar, inclusief toegangsbeheer en herstel. Dit kan in de praktijk continu getoetst worden wanneer een nieuwe functie in gebruik wordt genomen.
+ #strong[Gefaseerde onafhankelijkheid.] Beoordeel per migratiefase welke leveranciersafhankelijkheden verdwijnen en welke nieuwe beheerlast ontstaat.
+ #strong[Prijs-prestatieverhouding.] Bureauonderzoek en de experimenten wijzen uit dat de prijs/prestatie van Python notebooks met DuckDB en polars aanmerkelijk beter is dan Databricks/Spark: de transformaties kunnen met dezelfde snelheid worden uitgevoerd maar tegen factor 5 tot 8 lagere #emph[compute] kosten. Blijf dit periodiek monitoren, naarmate het volume en aantal van de workloads groeit. Doe dit ook voor de geleidelijke ingebruikname van andere open source technologieën.
+ #strong[Werkbaarheid voor ontwikkelteams.] Evalueer periodiek hoe data engineering teams het werken met Fabric vs.~de open source stack ervaren. Weeg werkplezier en persoonlijke voorkeuren van de data teams mee in technologie- en migratiekeuzes.

#heading(level: 3, outlined: false, numbering: none)[Kies consequent voor open standaarden en programmeertalen]
<kies-consequent-voor-open-standaarden-en-programmeertalen>
- Standaardiseer op elk niveau van de architectuur op open technologieën.
- Sla tabulaire data en geodata op in open formaten (Apache Parquet en GeoParquet).#footnote[Zie #link("https://parquet.apache.org/")[Apache Parquet] en #link("https://geoparquet.org/")[GeoParquet] specificaties voor details.]
- Gebruik Delta Lake als open tabelformaat zolang met Fabric wordt gewerkt omdat dit het meest effectief en handig in gebruik is binnen de Microsoft stack.#footnote[Conform documentatie #link("https://learn.microsoft.com/en-us/fabric/data-engineering/lakehouse-and-delta-tables")[Microsoft Fabric].] Deze keuze heeft een beperkte leveranciersafhankelijkheid tot gevolg: het is relatief eenvoudig om op termijn naar een ander open tabelformaat te migreren wanneer daartoe de keuze is gemaakt.
- Gebruik bij voorkeur Python notebooks met DuckDB en polars voor transformaties.#footnote[Conform documentatie #link("https://learn.microsoft.com/en-us/fabric/data-engineering/using-python-experience-on-notebook")[Microsoft Fabric].] Daarmee zijn de data engineering pipelines vanaf het begin minimaal afhankelijk van Fabric en kunnen ze op termijn makkelijk gemigreerd worden naar een ander dataplatform.
- Vermijd leverancierspecifieke dialecten zoals T-SQL. Dat voorkomt dat logica van de dataverwerking vastzit in gesloten Microsoft-systemen en houdt code overdraagbaar. Deze aanpak sluit aan bij Fabric OneLake, dat Apache Parquet en Delta Lake gebruikt.
- Beproef deze aanpak ook voor geodatatransformaties met DuckDB spatial en GeoParquet. Toets welke GIS-functies aanvullende componenten vereisen.

#pagebreak()
#heading(level: 3, outlined: false, numbering: none)[Kies open koppelvlakken voor consumptie en beheer van data]
<kies-open-koppelvlakken-voor-consumptie-en-beheer-van-data>
- Ontwikkel en beheer de business intelligence (BI) laag (ook wel de #emph[semantic layer] genoemd) in Power BI. Het belang van de semantic layer is enorm toegenomen met de komst van AI. Deze laag helpt agents de data goed te interpreteren. Volg de ontwikkeling van Apache Ossie#footnote[#link("https://ossie.apache.org/")[Apache Ossie].] als nieuwe standaard, waarmee migratie naar een open source BI tool op termijn makkelijker wordt gemaakt.
- Ga uit van OpenLineage#footnote[#link("https://openlineage.io/")[OpenLineage] is een standaard voor het verzamelen en analyseren van data lineage.] als toekomstige standaard voor #emph[data lineage] en metadata binnen het gehele platform. Verken het gebruik van OpenLineage-compatible tools zoals OpenMetaData en Marquez.
- Onderzoek het ontsluiten van data via APIs, met name de OData v4 standaard#footnote[#link("https://www.odata.org/")[OData].], in combinatie met de DCAT standaard.#footnote[#link("https://data.overheid.nl/ondersteuning/open-data/dcat")[Data Catalog Vocabulary (DCAT)] is een metadatastandaard voor de beschrijving van datasets.] Hierbij kan geleidelijk worden aangesloten op het Federatief Datastelsel vanuit de Interbestuurlijke datastrategie (IBDS).

#heading(level: 3, outlined: false, numbering: none)[Gefaseerd toewerken naar digitale soevereiniteit]
<gefaseerd-toewerken-naar-digitale-soevereiniteit>
Dit rapport schetst een geleidelijk groeipad in drie fasen.

+ #strong[Fase 1: gebruik Fabric met zo min mogelijk Microsoft-specifieke componenten.] Gebruik open engines en open formaten. Leg resterende afhankelijkheden vast in een beslissingslog, vergelijkbaar met #emph[architectural decision records], zodat bij een toekomstige migratie snel duidelijk is wat de migratielast is.
+ #strong[Fase 2: volledig open source dataplatform op Azure infrastructuur.] Stap af van Fabric en migreer de hele data stack naar een soeverein open source dataplatform. Dit betekent met name het gebruik van een nieuwe orchestrator zoals Dagster, en een open data lineage en metadata component zoals OpenMetaData of Marquez. Het platform draait nog wel binnen Microsoft Azure infrastructuur, met name Azure Kubernetes Service (AKS), Azure Data Lake Storage Gen2 (ADLS Gen2) en generieke functionaliteit op het gebied van identiteiten (EntraID) en beveiliging.
+ #strong[Soevereine cloud service provider.] Migreer de onderliggende infrastructuur container- en cloudopslag naar een Nederlandse of Europese provider conform de architectuur van de Nederlandse rijksoverheid.#footnote[#link("https://pgdi.nl/groups/view/7d10e3c4-540d-4b20-ac04-d4011a6a90dc/architectuurraad-en-architectuurwerkgroepen/files/e512fb49-e271-4980-8edb-9c740e970c00")[Ontwerp versie 0.9 Soevereine Overheidscloud].]

#pagebreak()
= Inleiding
<inleiding>
== Een gedeeld datafundament voor drie gemeenten
<een-gedeeld-datafundament-voor-drie-gemeenten>
De gemeenten Hoeksche Waard, Nissewaard en Voorne aan Zee werken samen aan de implementatie van Microsoft Fabric als fundament voor hun gezamenlijk dataplatform. Zij koppelen deze technische inrichting vanaf het begin aan een gedeelde werkwijze, zodat:

- de gemeenten kennis delen;
- dataproducten onderling uitwisselbaar zijn;
- teams vervangbaar en flexibel inzetbaar blijven.

Een belangrijk uitgangspunt is het borgen van digitale soevereiniteit: het vermogen van gemeenten om autonoom regie te voeren over hun data, algoritmes en technologische keuzes, zonder structurele afhankelijkheid van één leverancier of platform. De gemeenten kiezen daarom niet alleen voor wat nu werkt. Ze bepalen ook wat nodig is om in de toekomst zelfstandig te blijven. De gemeenten nemen daarom vanaf de start een migratiestrategie mee in het ontwerpproces. Deze strategie biedt een onderbouwde routekaart om afhankelijkheidsrisico's (zoals leveranciersafhankelijkheid) te beheersen. Dat is nodig wanneer technologie verandert, licentiekosten sterk stijgen of Microsoft de strategie rond Fabric wijzigt.

De gemeenten maken bewuste ontwerpkeuzes over de technologische componenten. Is er een open source alternatief beschikbaar? Wat kost migratie bij een overstap? Welke keuzes beperken overdraagbaarheid of hergebruik? Welke versterken samenwerking?

Het doel is een gedragen en vastgesteld document met de ontwerpkeuzes, inclusief hun impact op migratie en beheer. Waar mogelijk delen de gemeenten de resultaten van dit traject met andere overheden via publicatie op het VNG-platform, zodat ook anderen kunnen profiteren van deze aanpak.

== Minimale afhankelijkheid van leveranciers #emph[by design]
<minimale-afhankelijkheid-van-leveranciers-by-design>
Het vroegtijdig ontwerpen van een exitstrategie biedt drie strategische voordelen: 

- #strong[Risicobeheersing:] grip op leveranciersafhankelijkheid en behoud van digitale soevereiniteit. De gemeenten voorkomen ongewenste afhankelijkheid van één leverancier of gesloten platform.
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
#ref(<sec-lakehouse>, supplement: [Hoofdstuk]) beschrijft een referentiearchitectuur voor een dataplatform op basis van de lakehouse architectuur. Dit hoofdstuk beschrijft de componenten, legt uit welke standaarden belangrijk zijn en toont hoe een referentie-implementatie met open source componenten eruitziet. #ref(<sec-fabric-lakehouse>, supplement: [Hoofdstuk]) beschrijft hoe een lakehouse implementatie op Fabric eruitziet en licht de opties en keuzes toe. #ref(<sec-discussie-aanbeveling>, supplement: [Hoofdstuk]) beschrijft hoe de gemeenten Fabric kunnen gebruiken, zodat ze op termijn kunnen overstappen naar data interoperabiliteit en digitale soevereiniteit.

#pagebreak()
= Lakehouse referentiearchitectuur
<sec-lakehouse>
== De evolutie van dataplatformen
<de-evolutie-van-dataplatformen>
De manier waarop organisaties hun data opslaan en analyseren heeft zich in de afgelopen decennia in drie generaties ontwikkeld.#footnote[Armbrust et al.~(2021), #link("https://vldb.org/cidrdb/papers/2021/cidr2021_paper17.pdf")[The Lakehouse: A New Generation of Open Platforms that Unify Data Warehousing and Analytics].] Elke generatie loste een probleem van de vorige op, maar introduceerde daarbij ook weer nieuwe uitdagingen. Deze ontwikkeling helpt om de keuzes rond Microsoft Fabric te plaatsen.

De #strong[eerste generatie], het datawarehouse, ontstond toen organisaties hun gegevens gestructureerd wilden ontsluiten voor rapportages en managementinformatie. Organisaties harmoniseerden alle data volgens strikte regels en laadden die in één centrale, gesloten database. Dat werkte voor tabulaire data, maar opschalen werd al snel duur. Bovendien kon dit type systeem niet omgaan met de groeiende hoeveelheid ongestructureerde data, zoals vrije tekst, beeld en geluid.

De #strong[tweede generatie] voegde daarom een datalake toe: een goedkope, flexibele opslagplaats voor alle ruwe data, gestructureerd en ongestructureerd. Een datalake was destijds minder betrouwbaar en minder snel voor klassieke rapportages. Het oude datawarehouse bleef daarom nodig. Organisaties draaiden zo twee systemen naast elkaar. Dat maakte de architectuur complex en foutgevoelig: organisaties kopieerden data voortdurend heen en weer. Dat leidde tot verouderde gegevens, dubbele administratie en onduidelijkheid over de juiste versie.

De #strong[derde generatie], het lakehouse, combineert de eigenschappen van beide eerdere generaties in één platform. Een softwarelaag boven op de goedkope opslag van een datalake geeft dat datalake de betrouwbaarheid, snelheid en beheersbaarheid die voorheen alleen een datawarehouse bood. Een apart, tweede systeem is niet meer nodig. Rapportages, data science en kunstmatige intelligentie werken rechtstreeks op dezelfde data, opgeslagen in open, niet-merkgebonden formaten. Deze combinatie van eenvoud, lage kosten en open standaarden vormt het uitgangspunt voor dit rapport.

Samengevat ontwikkelen dataplatformen zich van gesloten en monolithisch (eerste generatie), via flexibel maar gefragmenteerd (tweede generatie), naar geïntegreerd en modulair op basis van open standaarden (derde generatie: het lakehouse).

#wideblock(side: "outer")[
#box(image("images/generations-data-platforms.png"))

]


== Eerste generatie
#strong[Het datawarehouse (DWH)]

- #strong[Architectuur:] Strikte ETL-processen (Extract, Transform, Load) laadden data uit operationele bronsystemen rechtstreeks in een gecentraliseerd, relationeel datawarehouse voor Business Intelligence (BI) en rapportages.
- #strong[Ontwerpprincipes:]
  - Sterke koppeling: Rekenkracht (#emph[compute]) en opslag (#emph[storage]) waren onlosmakelijk met elkaar verbonden, meestal op specifieke on-premises hardware.
  - Schema-on-write & Gesloten formaten: Systemen vereisten strikt gestructureerde data in een propriëtair (gesloten) databaseformaat, voordat die data bruikbaar was.
- #strong[Beperkingen:] Opschalen bij grote hoeveelheden data was kostbaar. Daarnaast was deze architectuur ongeschikt voor ongestructureerde of semi-gestructureerde data (zoals video, audio en tekst), waarvan de hoeveelheid snel toenam.

== Tweede generatie
#strong[Datalake als landingzone voor het datawarehouse]

- #strong[Architectuur:] Om de kosten te drukken en ongestructureerde data op te vangen, introduceerde men het datalake (eerst Hadoop, later cloud opslag zoals AWS S3). Omdat datalakes destijds echter geen ACID-transacties boden en slecht presteerden op SQL, bleef een datawarehouse noodzakelijk. Dit leidde tot een complexe 'twee-laagse' (two-tier) architectuur: alle ruwe data ging eerst naar het datalake, waarna extra ETL-pipelines een select deel kopieerden naar een downstream datawarehouse (zoals Redshift of Snowflake) voor BI.
- #strong[Ontwerpprincipes:]
  - Ontkoppeling van compute en storage: Vooral in de cloud scheidden organisaties opslag van rekenkracht, wat flexibeler schalen mogelijk maakte.
  - Schema-on-read & Open formaten: Organisaties sloegen data in ruwe vorm op in open bestandsformaten (zoals Apache Parquet of ORC).
- #strong[Beperkingen:] Hoge complexiteit door dubbele administratie. Dit leidde vaak tot data staleness (verouderde data in het warehouse), betrouwbaarheidsproblemen bij het synchroon houden van beide systemen, en gefragmenteerde tooling (BI werkte op het warehouse, terwijl data science/machine learning direct op het onbetrouwbare datalake moest werken).

== Derde generatie
#strong[Lakehouse architectuur]

- #strong[Architectuur:] De lakehouse-architectuur elimineert de noodzaak voor een aparte datawarehouse-laag bovenop het datalake. Het combineert de beheersbaarheid en SQL-prestaties van een datawarehouse met de lage kosten en flexibiliteit van een datalake in één enkel platform.
- #strong[Ontwerpprincipes:]
  - Transactionele metadatalaag op open opslag: Een open beheersoftwarelaag (zoals Delta Lake of Apache Iceberg) direct op goedkope cloud object storage geeft het datalake warehouse-functies. Voorbeelden zijn ACID-transacties, datagovernance, versiebeheer (time-travel) en schema-enforcement.
  - Direct-Access & Geünificeerd platform: Traditionele BI (met SQL-prestaties dankzij caching en indexering) en data science en Machine Learning (ML) workloads werken rechtstreeks op dezelfde, open opslaglaag. Datakopieën of downstream warehouses zijn niet meer nodig.
- #strong[Beperkingen:] Dit is een relatief nieuwe architectuur. Dat heeft geleid tot een groot aantal tools en technieken. Sinds enkele jaren convergeert de lakehouse architectuur naar een set van open standaarden en open source componenten. Dit is het startpunt van dit rapport.

#pagebreak()
== Definitie van een lakehouse
<definitie-van-een-lakehouse>
De lakehouse architectuur is op dit moment een veel gebruikte (3e generatie) architectuur voor een data- en analyseplatform. Het platform ondersteunt een breed scala aan databronnen, formaten en verwerkingen. Gebruikers kunnen hun data inladen, opslaan, verwerken en analyseren in een veilige digitale werkomgeving. Hoewel veel organisaties de lakehouse-oplossing gebruiken, bestaat er geen 'officiële' referentiearchitectuur voor een lakehouse.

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

=== Eenvoud
#heading(level: 4, outlined: false, numbering: none)[Architecturale eenvoud & onderhoudbaarheid]
<architecturale-eenvoud-onderhoudbaarheid>
- #emph[Uitdaging:] Conventionele architecturen vereisen afzonderlijke datalakes en bedrijfseigen (#emph[proprietary]) datawarehouses die parallel werken. Dat leidt tot een complexe infrastructuur en hoge onderhoudskosten.
- #emph[Eis:] Het platform moet opslag en metadatabeheer consolideren in één architecturale laag. Het moet de noodzaak wegnemen om afzonderlijke polyglotte query-engines en infrastructuursilo's te onderhouden. Dat verkleint het risico op software- en systeemfouten.

=== Lage TCO
#heading(level: 4, outlined: false, numbering: none)[Lage Total cost of ownership (TCO)]
<lage-total-cost-of-ownership-tco>
- #emph[Uitdaging:] Dubbele systemen leiden tot hoge operationele kosten door redundante rekenkracht (#emph[compute]), licenties voor bedrijfseigen warehouse-engines en hoog resourceverbruik.
- #emph[Eis:] Het systeem moet de totale eigendomskosten (TCO) optimaliseren door goedkope objectopslag te gebruiken voor alle fasen van de datalevenscyclus. De compute-infrastructuur moet tijdelijk (#emph[transient]) zijn en naar nul schalen wanneer geen query's draaien.

=== Efficiëntie
#heading(level: 4, outlined: false, numbering: none)[Efficientie]
<efficientie>
- #emph[Uitdaging:] Analytische processen in 2-laags opstellingen zijn traag. Pas na extractie uit het datalake, transformatie en laden in het datawarehouse kunnen zakelijke gebruikers er query's op uitvoeren.
- #emph[Eis:] Het systeem moet de end-to-end datalatentie (#emph[Time-to-Insight]) minimaliseren door query's direct uit te voeren op data die in de open lakehouse-opslaglaag binnenkomt. Het moet de noodzaak voor datatussenstappen (#emph[staging]) tussen platforms elimineren.

=== Dataconsistentie
#heading(level: 4, outlined: false, numbering: none)[Dataconsistentie]
<dataconsistentie-1>
- #emph[Uitdaging:] Parallelle systemen dwingen tot redundante opslag van meerdere kopieën van dezelfde dataset op beide platforms. Dat leidt tot #emph[data drift], synchronisatieproblemen en versieconflicten.
- #emph[Eis:] De architectuur moet een #emph[Single Source of Facts] afdwingen. Alle workloads (BI, Streaming, AI) moeten dezelfde fysieke bestanden lezen. Dat borgt data-integriteit, consistency en identieke queryresultaten, ongeacht de clientapplicatie.

=== Betrouwbaarheid
#heading(level: 4, outlined: false, numbering: none)[Betrouwbaarheid van data en governance]
<betrouwbaarheid-van-data-en-governance>
- #emph[Uitdaging:] Het synchroniseren van data tussen een afzonderlijk lake en warehouse vereist complexe, kwetsbare ETL/ELT-pipelines. Deze pipelines zijn foutgevoelig. Daardoor raakt de herkomst van data (#emph[data lineage]) onduidelijk en zijn statistieken verouderd of onbetrouwbaar.
- #emph[Eis:] Het systeem moet datatransities abstraheren via uniforme tabelformaten (zoals Iceberg, Delta of Hudi) met ingebouwde #emph[time-travel], auditlogs en dataversionering. Het platform moet centraal beveiligings- en governancebeleid rechtstreeks afdwingen op de opslag- en tabellaag. Dat elimineert foutmodi bij datasynchronisatie en vergroot de nalevingstransparantie (#emph[compliance]).

#pagebreak()
== Open standaarden
<open-standaarden>
Digitale soevereiniteit begint bij de taal en het formaat waarin organisaties data vastleggen en uitwisselen. Zolang een organisatie afhankelijk is van de gesloten, merkgebonden formaten van één leverancier, is haar data 'opgesloten'. Overstappen naar een andere partij betekent dan een kostbaar en risicovol migratietraject. Open standaarden draaien deze afhankelijkheid om. Een open standaard is een publiek gedocumenteerde, niet-merkgebonden afspraak over hoe data wordt opgeslagen, beschreven en getransporteerd. Meerdere leveranciers en open source projecten ondersteunen dezelfde afspraak. Daardoor kunnen verschillende tools dezelfde data lezen en bewerken, zonder dubbele kopieën en zonder vertaalslagen.

Het is goed om het verschil tussen een open standaard en een open source software te maken. Een open standaard heeft vaak een referentie implementatie die open source is. Dit is echter niet altijd het geval. Omgekeerd kunnen open source projecten #emph[niet] gebaseerd zijn op open standaarden. Studies wijzen uit dat open standaarden en open source software belangrijk zijn in het doorbreken van marktmacht van leveranciers. Dat wil zeggen: meer open standaarden en open source hebben vaak betere marktwerking tot gevolg, en dus lagere prijzen en minder leveranciersafhankelijkheid.

Daarnaast is het vaak het geval dat een open source project door commerciele bedrijven wordt gesponsord. Een voorbeeld hiervan is de de overname van DuckDB Labs door Amazon in augustus van dit jaar. Het feit dat een commercieel bedrijf veel zeggenschap krijgt over een open source project is niet per se slecht. In het geval van DuckDB, hebben de oprichters vanaf het begin een onderscheid gemaakt tussen DuckDB Foundation (de stichting die de open source code beheert) en DuckDB Labs (het bedrijf dat DuckDB commercieel exploiteert). Een toekomstig succes van Amazon met DuckDB Labs kan juist een positieve invloed hebben: DuckDB als technologie wordt dan breed gebruikt waaarmee het open source project grote kritische massa krijgt en daarmee beter in staat is continuiteit te waarborgen.

Naast open standaarden Hierna past denk ik een paragraaf over open source en open standaarden gezien de discussie over overname Duckdb door Amazon. Kan snel verkeerd worden opgevat. Ik weet nog niet goed dit te verwoorden. In ieder geval wordt van opensource wel eens gedacht dat dit automatisch goed is voor souvereiniteit. Licentiemodellen en support door marktpartijen doen er toe. \[toevoegen in paragraag 2.7 is ook een goede optie\]

#link("https://www.data-landscape.com/")[data-landscape.com] geeft een overzicht van de belangrijkste talen en formaten voor data, geordend naar de functies #emph[definitie], #emph[opslag], #emph[verplaatsing], #emph[transformatie], #emph[vindbaarheid] en #emph[beheer]. Het overzicht toont de standaarden en componenten waaruit organisaties kunnen kiezen voor hun 'data stack': de standaarden, formaten en protocollen #emph[rondom] de data. Die standaarden bepalen of data herbruikbaar, uitwisselbaar en overdraagbaar is. Voor de gemeenten zijn open standaarden daarmee de kern van de exitstrategie. Ze maken het mogelijk om componenten te vervangen, teams uit te wisselen en op termijn van platform te wisselen. De gemeenten hoeven de data dan niet opnieuw op te bouwen.

Voor dit traject beperken we ons tot de open standaarden die relevant zijn voor de opslag en verwerking van tabulaire data binnen een lakehouse. We onderscheiden de volgende lagen en de daarbij relevante standaarden in de kantlijn:

- #strong[Query engine]#footnote[#link("https://datafusion.apache.org/")[Apache DataFusion], #link("https://spark.apache.org/")[Apache Spark], #link("https://duckdb.org/")[DuckDB] en #link("https://pola.rs")[polars].] --- de motor die de data daadwerkelijk bevraagt en bewerkt, hetzij met SQL-queries, hetzij met dataframe-bewerkingen. De keuze van engine bepaalt in belangrijke mate hoe data engineers werken, alsook de performance en kosten.
- #strong[Catalogus- en tabelformaat]#footnote[#link("https://iceberg.apache.org/")[Apache Iceberg], #link("https://hudi.apache.org/")[Apache Hudi], #link("https://delta.io/")[Delta Lake], #link("https://ducklake.select")[DuckLake] en #link("https://lance.org/")[Lance].] --- de laag die losse bestanden logisch samenbrengt tot datasets en tabellen, en die functies als transacties, versiebeheer en schema-evolutie mogelijk maakt. Dit is de laag die het datalake 'warehouse-waardig' maakt.
- #strong[Bestandsformaat voor opslag]#footnote[#link("https://parquet.apache.org/")[Apache Parquet], #link("https://orc.apache.org/docs/")[Apache Orc] en #link("https://lance.org/")[Lance].] --- de manier waarop tabulaire data fysiek wordt gecodeerd en op schijf wordt weggeschreven.
- #strong[Geheugenformaat]#footnote[#link("https://arrow.apache.org/")[Apache Arrow].] --- de manier waarop data in het werkgeheugen (RAM) wordt georganiseerd tijdens verwerkingen zorgt ervoor dat verschillende engines data snel en zonder conversie kunnen uitwisselen.
- #strong[Database­connectiviteit]#footnote[#link("https://arrow.apache.org/adbc/current/index.html")[Arrow Database Connectivity (ADBC)].] --- de afspraak over hoe tabulaire data over een netwerk wordt getransporteerd tussen systemen.
- #strong[Data lineage]#footnote[#link("https://openlineage.io/")[OpenLineage].] --- standaard voor het genereren, verzamelen en analyseren van data lineage.
- #strong[Telemetrie]#footnote[#link("https://opentelemetry.io/")[OpenTelemetry].] --- standaard voor het genereren, verzamelen en analyseren van logs en operationele data van systemen.

Deze standaarden hebben gemeen dat ze #emph[column-oriented] zijn: ze organiseren data per kolom in plaats van per rij. Dat versnelt analytische bewerkingen op grote datasets. De lagen sluiten op elkaar aan: Parquet voor kolomgeoriënteerde opslag, Arrow in het geheugen en ADBC over het netwerk. Zo ontstaat een samenhangend, open fundament waarop verschillende query-engines uitwisselbaar werken.

Verschillende leveranciers bieden een centrale, geüniformeerde datagovernance-laag boven op de open catalogus- en tabelformaten. Databricks heeft hiervoor #link("https://www.unitycatalog.io/")[Unity catalog], Microsoft biedt dit met #link("https://learn.microsoft.com/en-us/fabric/onelake/onelake-overview")[OneLake]. Beiden ondersteunen Apache Iceberg en Delta Lake.#footnote[Databricks, #link("https://docs.databricks.com/aws/en/tables/managed")[Unity Catalog managed tables for Delta Lake and Apache Iceberg], 22 september 2026; Microsoft Learn, #link("https://learn.microsoft.com/en-us/fabric/onelake/onelake-overview")[What is OneLake?], 23 augustus 2026.].

== Componenten van een lakehouse platform
<componenten-van-een-lakehouse-platform>
#wideblock(side: "outer")[
#box(image("images/srdp-component-view.png"))

]


Om de referentiearchitectuur concreet te maken, beschrijven we een bestaande referentie-implementatie die volledig op open source draait: het #strong[Single-Repo Data Platform (SRDP)].#footnote[SRDP -- Single-Repo Data Platform, #link("https://docs.srdphub.com/")[documentatie] en #link("https://srdphub.com/")[projectsite]. SRDP is een open source referentieplatform waarin de hier beschreven componenten als één samenhangend dataplatform zijn uitgewerkt.] SRDP laat zien hoe open source componenten de functies van een lakehouse-platform invullen en samen één geheel vormen. We lichten de belangrijkste bouwstenen toe.

=== Orchestratie
<orchestratie>
Een orchestrator stuurt de kern van de dataverwerking aan. Deze component bepaalt welke bewerkingen in welke volgorde en op welk moment draaien. SRDP gaat hierbij uit van de principes van #strong[functionele benadering van data engineering] en #strong[software-defined assets] (zie kader). #strong[Dagster] is een van de meest gebruikte open source orchestrators die deze principes heeft geïmplementeerd en wordt daarom binnen SRDP gebruikt. Dagster maakt een strikte scheiding tussen de gebruikerscode (de pipelines), de webinterface en de achtergrondprocessen die planningen en triggers afhandelen. Deze scheiding maakt het mogelijk om pipeline-code onafhankelijk te updaten en te isoleren.

#block[
#callout(
body: 
[
Een #strong[functionele benadering van data engineering] gaat uit van het paradigma van functioneel programmeren. Alle transformaties op de data worden uitgevoerd met behulp van pure functies, d.w.z. dat elke functie:

- expliciet aangeeft welke argumenten het als input nodig heeft;
- bij dezelfde input dezelfde output genereert;
- geen verborgen bijwerkingen (#emph[side effects]) heeft;
- geen gedeelde, veranderlijke globale toestand (#emph[state]).

De functionele benadering sluit aan bij het concept van #strong[software-defined assets (SDA)], waarin alle datasets en -producten op een declaratieve manier worden gedefinieerd. Dit in tegenstelling tot eerste generatie orchestrators, die uitgaan van procedurele, taakgerichte scripts.#footnote[Zie #link("https://www.rilldata.com/blog/the-rise-of-the-declarative-data-stack")[The Rise of the Declarative Data Stack] voor meer details.]

De combinatie van functioneel programmeren en SDA maakt het makkelijker om afhankelijkheden tussen de verschillende transformaties te onderhouden. Afhankelijkheden worden automatisch afgeleid uit functieparameters of codestructuren. Hiermee kan de #emph[directed acyclic graph] automatisch worden gegenereerd (en hoeft dus niet meer met de hand worden bijgehouden).

Daarnaast is het makkelijker om de gehele data pipeline te reconciliëren: in plaats van volledige pipelines op een blinde timer te laten draaien, vergelijkt de orchestrator de gedeclareerde asset-toestand met de werkelijke opgeslagen toestand om ontbrekende partities, verouderde data of stroomopwaartse afwijkingen (drift) te herstellen. Herberekeningen kunnen granulair worden gedaan: individuele data-assets kunnen onafhankelijk van elkaar worden gematerialiseerd, getest of achteraf worden gevuld (#emph[backfilling]).

]
, 
title: 
[
Een functionele benadering van data engineering met software-defined assets
]
, 
background_color: 
brand-color-background.primary
, 
icon_color: 
brand-color.primary
, 
icon: 
fa-info()
, 
body_background_color: 
brand-color.background
)
]
In #ref(<sec-fabric-lakehouse>, supplement: [Hoofdstuk]) zal een vergelijking van deze aanpak worden gemaakt in relatie tot Fabric Data Factory en Airflow, zijnde de twee orchestrators die het meest binnen Fabric worden gebruikt.

=== Transformatie en analyse
<transformatie-en-analyse>
Voor het bewerken, analyseren en modelleren van data gaat SRDP uit van Python-gebaseerde datapipelines. Hierin komen de open reken-engines uit #ref(<sec-lakehouse>, supplement: [Hoofdstuk]) samen: Python-code voert transformaties uit met engines als DuckDB en polars, rechtstreeks op de open opslaglaag.

=== Opslag, tabelformaat en catalogus
<opslag-tabelformaat-en-catalogus>
DuckLake is de geprefereerde lakehouse-component, omdat het gebruik maakt van een transactionele database voor de catalogus en daarmee makkelijker is te implementeren in vergelijking tot Apache Iceberg of Delta Lake.

=== Publicatie en gebruik
<publicatie-en-gebruik>
Voor het ontwikkelen van rapporten, dashboards en andere informatieproducten gebruikt SRDP onder andere #strong[Marimo] (interactieve notebooks), #strong[Streamlit] of #strong[Shiny for Python] (volwaardige apps). Rapportage is daarmee een integraal onderdeel van het platform en geen losstaande, handmatige stap. Toegang tot het lakehouse gebeurt zoveel mogelijk via APIs. Om de toegang tot het lakehouse te standaardiseren, gaat SRDP uit van gestandaardiseerde REST APIs.#footnote[REST APIs conform de #link("https://www.openapis.org/")[OpenAPI] specificatie.] Nu zijn er verschillende soorten APIs: afhankelijk van de context, domein of industrie zijn hiervoor vaak standaarden afgesproken. #strong[Open Data Protocol (OData) v4]#footnote[#link("https://www.odata.org/")[OData.org].] is een open protocol voor het bouwen en gebruiken van REST-API's voor secundair gebruik. OASIS heeft het gestandaardiseerd, en het is goedgekeurd als ISO/IEC-standaard. Het definieert uniform en leverancieronafhankelijk hoe afnemers data opvragen, filteren, pagineren en van metadata voorzien en wordt onder meer gebruikt door het CBS. Aanvullend hierop is de DCAT#footnote[#link("https://data.overheid.nl/ondersteuning/open-data/dcat")[Data Catalog Vocabulary (DCAT)]] de belangrijkste metadatastandaard om datasets en de (OData-)API te beschrijven en vindbaar te maken.

=== Data lineage en telemetrie
<data-lineage-en-telemetrie>
OpenLineage en OpenTelemetry worden als standaard gebruikt voor data lineage respectievelijk monitoring van de systemen (telemetrie). Deze standaarden worden door veel open source pakketten ondersteund. Voor OpenLineage wordt Marquez of OpenMetaData geadviseerd, voor OpenTelemetry wordt ClickStack#footnote[#link("https://clickhouse.com/clickstack")[ClickStack].] geadviseerd.

=== Identiteit en toegang
<identiteit-en-toegang>
Het SRDP-platform is beveiligd met voorzieningen voor authenticatie en autorisatie. SRDP combineert hiervoor een identity provider (Zitadel) met een reverse proxy (Traefik) en een authenticatie-laag (OAuth2-Proxy). Het platform verifieert elke gebruiker die een dienst benadert eerst via een gestandaardiseerd inlogprotocol (OIDC). Dit borgt dat alleen geautoriseerde gebruikers toegang krijgen en dat beheerders het toegangsbeleid centraal beheren. Dat is een randvoorwaarde voor governance en compliance. Bij Fabric gebruiken de gemeenten Microsoft Azure functionaliteit voor identiteit en toegang.

=== Gedeelde infrastructuur
<gedeelde-infrastructuur>
Onder deze componenten ligt een gedeelde basislaag: een relationele database (in SRDP PostgreSQL) voor de metadata en werkgegevens van de platformdiensten zelf, plus de opslag-, netwerk- en volumelagen waarop alles draait. Belangrijk is dat SRDP zowel lokaal (via Docker Compose) als in de cloud (via Kubernetes/Helm) op dezelfde logische wijze draait.#footnote[Zie de hoofdstukken #link("https://docs.srdphub.com/03-architecture/")[Architecture & Conventions] en #link("https://docs.srdphub.com/04-usage/")[Usage & Verification] van de SRDP-documentatie voor de volledige service-topologie en het gebruik.] Dat onderstreept een principe: de componenten gebruiken open standaarden en containers. Het platform is daardoor niet gebonden aan één omgeving en is verplaatsbaar.

Een lakehouse-platform bestaat dus uit afgebakende, uitwisselbare bouwstenen: identiteit en toegang, orchestratie, transformatie/analyse, rapportage en gedeelde infrastructuur. In het volgende hoofdstuk gaan wij in hoe Microsoft Fabric elk van deze functies kan invullen. Steeds geldt de vraag welke invulling de gemeenten het meest onafhankelijk en overdraagbaar houdt.

#pagebreak()
= Lakehouse in Fabric
<sec-fabric-lakehouse>
Dit hoofdstuk vertaalt de referentiearchitectuur uit #ref(<sec-lakehouse>, supplement: [Hoofdstuk]) naar een voorgestelde invulling met Microsoft Fabric. Uitgangspunt hierbij is de lakehouse architectuur op Fabric zoals door Microsoft is beschreven.#footnote[#link("https://learn.microsoft.com/en-us/azure/architecture/example-scenario/data/greenfield-lakehouse-fabric")[Greenfield lakehouse on Microsoft Fabric].]

#wideblock(side: "outer")[
#figure([
#box(image("index_files/mediabag/greenfield-lakehouse.svg"))
], caption: figure.caption(
position: bottom, 
[
Greenfield lakehouse implementatie met daarin 1) Data Factory als orchestrator; 2) Gebruik van notebooks voor transformaties; 3) Real-time ingestie van streaming data; 4) Real-time analytics en 5) Publicatie en gebruik van data door verschillende afnemers. Tevens getoond (zonder nummer) zijn OneLake als de centrale dataopslag en Purview voor data lineage.
]), 
kind: "quarto-float-fig", 
supplement: "Figuur", 
)


]


In het onderstaande wordt achtereenvolgens beschreven hoe de Data Factory, Fabric notebooks, OneLake en publicatie van data kunnen worden ingericht. Real-time data ingestie en analyse zijn niet in scope en worden derhalve niet behandeld.

== Orchestratie
<orchestratie-1>
Fabric Data Factory (FDF) is de standaard orchestrator binnen Fabric. Binnen FDF kan worden gewerkt met een #emph[drag-and-drop] grafische user interface of met een #emph[code-first] manier van werken via een IDE. Voor dat laatste kunnen Airflow jobs in FDF worden gebruikt.

Gegeven de voorkeur voor een #emph[code-first] aanpak, zijn experimenten gedaan met Apache Airflow jobs binnen FDF. Het idee is dat het gebruik van een open source standaard als Airflow de afhankelijkheid van Fabric verlaagt en alle orchestrator-gerelateerde code makkelijker te migreren is. De resultaten van de experimenten zijn samengevat in onderstaand kader. Omdat alleen een oude versie van Airflow beschikbaar is die geen SDA's ondersteunt en vanwege de hoge computekosten, is Airflow voorlopig afgevallen als orchestrator.

#block[
#callout(
body: 
[
#strong[Geteste versie]

- Airflow 2.10.5 met Python 3.12. Dit is een oudere versie van Airflow die SDA's niet ondersteunt; dat is pas beschikbaar in versie 3.
- geen private en virtuele netwerken.#footnote[Microsoft Learn, #link("https://learn.microsoft.com/en-us/fabric/data-factory/apache-airflow-jobs-concepts")[Apache Airflow jobs concepts], bijgewerkt 19 juni 2026; Ateko, #link("https://ateko.com/en/blog/from-pipelines-to-power-orchestrating-enterprise-data-with-apache-airflow-and-microsoft-fabric")[From pipelines to power: orchestrating enterprise data with Apache Airflow and Microsoft Fabric].]

#strong[Voordelen]

- Duidelijk overzicht van wat wanneer heeft gedraaid en wat wanneer is gefaald.
- Overzicht over meerdere pipelines op één plek.
- Alles wordt als code vastgelegd, met monitoring op één plek.

#strong[Nadelen]

- Het opzetten was lastig, met name rond service principals en security groups.
- De UI is lastiger dan die van de basis Data Factory.
- Configuratie wordt niet hergebruikt: bij het aanmaken van een tweede job moet alles opnieuw worden ingesteld. Bij 20 jobs rijst de vraag of secrets dan ook 20 keer vervangen moeten worden.
- Airflow draait continu en verbruikt volgens metingen uit de werksessie #strong[5 CU non-stop].

]
, 
title: 
[
Bevindingen Apache Airflow Jobs in Fabric Data Factory
]
, 
background_color: 
brand-color-background.primary
, 
icon_color: 
brand-color.primary
, 
icon: 
fa-info()
, 
body_background_color: 
brand-color.background
)
]
Het gebruik van #strong[Dagster] met Fabric is ook overwogen.#footnote[Zie #link("https://dagster.io/vs/dagster-vs-azure-data-factory")[Dagster vs.~Azure Data Factory]] Het werd snel duidelijk dat dit bewerkelijk is, omdat Dagster dan in Microsoft Azure draait #emph[naast] Microsoft Fabric, wat naar verwachting veel extra integratiewerk met zich meebrengt en hier geen documentatie van beschikbaar is.

Als een hybride, tussentijdse oplossing is een combinatie van Fabric notebooks met een lichtgewicht open source orchestrator zoals Apache Hamilton#footnote[#link("https://hamilton.apache.org/")[Apache Hamilton]] of Dagster core.#footnote[D.w.z. dat we alleen de kernfuncties van Dagster gebruiken voor het definiëren van de functies en assets, maar niet de webserver of andere componenten gebruiken.] Een notebook draait volgens een schema of als activiteit in een Data Factory-pipeline.#footnote[Microsoft Learn, #link("https://learn.microsoft.com/en-us/fabric/data-engineering/author-execute-notebook")[Develop, execute, and manage Microsoft Fabric notebooks], bijgewerkt 7 augustus 2026.] Deze aanpak heeft als voordeel dat het merendeel van de transformatiecode bij een toekomstige migratie makkelijk kan worden hergebruikt.

#NormalTok("[TODO: bevinding toevoegen.]");.

#block[
#callout(
body: 
[
#strong[Geteste versie]

- Dagster core vx.x.x
- Python 3.x

#strong[Voordelen]

- …
- …

#strong[Nadelen]

- …
- …

]
, 
title: 
[
Bevindingen hybride orchestratie in Fabric
]
, 
background_color: 
brand-color-background.primary
, 
icon_color: 
brand-color.primary
, 
icon: 
fa-info()
, 
body_background_color: 
brand-color.background
)
]
== Transformatie en analyse
<transformatie-en-analyse-1>
Datatransformaties in Fabric worden uitgevoerd in notebooks, waarbij Spark#footnote[#link("https://spark.apache.org/faq.html")[Apache Spark].] de aanbevolen #emph[compute engine] is. Tegelijkertijd ondersteunt Fabric ook DuckDB en polars.#footnote[Microsoft Learn, #link("https://learn.microsoft.com/en-us/fabric/data-engineering/using-python-experience-on-notebook%7D")[Use Python experience in notebooks].] Verschillende studies hebben inmiddels aangetoond dat DuckDB en polars betere prijs-prestatieverhouding leveren voor analytische workloads tot 1 TB.#footnote[Zie o.a. #link("https://pola.rs/posts/polars-pyspark-benchmarks/")[polars vs.~pyspark] en #link("https://dev.to/firfircelik/duckdb-20-vs-polars-vs-spark-on-one-machine-150m-rows-under-a-45-gib-cap-h38")[DuckDB 2.0 vs Polars vs Spark on One Machine].] Het feit dat Decathlon is overgestapt van Spark naar polars#footnote[#link("https://pola.rs/posts/case-decathlon/")[Polars at Decathlon: Ready to Play?]] en de overname van DuckDB Labs door AWS#footnote[#link("https://aws.amazon.com/blogs/big-data/aws-and-ducklabs-building-the-future-of-analytics-together/")[AWS and DuckLabs: Building the future of analytics together]] leveren voldoende aanwijzingen dat deze engines het meest geschikt zijn voor de gemeenten gegeven hun datavolumes.

Een benchmark van Endjin vergelijkt de prestaties van DuckDB en Spark #emph[binnen] een Fabric notebook.#footnote[Endjin, #link("https://endjin.com/blog/fabric-performance-benchmarking-spark-versus-python-notebooks")[Fabric performance benchmarking: Spark versus Python notebooks], 22 april 2026.] Deze benchmark wijst uit dat DuckDB en polars een factor 8 goedkoper zijn dan PySpark. Onderstaande tabel geeft deze resultaten weer voor het verwerken van een dataset met circa 30 miljoen rijen, ongeveer 5 GB ruwe CSV-data. Hierbij is uitgegaan van de default configuratie voor een PySpark notebook (2x 8 cores 56 GB geheugen, kosten 8 CU per seconde) en Python notebook (2 vCores, 1 CU per seconde). Alhoewel DuckDB en polars 6% resp. 39% langzamer zijn, zijn kosten in deze de doorslaggevende factor om te kiezen voor DuckDB en polars als de standaard #emph[compute engine] binnen Fabric notebooks.

#table(
  columns: 4,
  align: (auto,center,center,center,),
  table.header([Configuratie], [CUs/s], [Mediaan verwerkingstijd (s)], [Geindexeerd],),
  table.hline(),
  [PySpark], [8], [125.691], [100],
  [DuckDB], [1], [133.59], [106],
  [polars], [1], [174.876], [139],
  [pandas], [1], [275.515], [219],
)
DuckDB en polars werken direct #emph[out-of-the-box] in een Fabric Python-notebook. Prestaties hangen af van de omvang van de data: bij grotere en complexere queries is DuckDB sneller. Bij kleinere datasets zijn Polars en Pandas efficiënter, omdat het inladen van data in DuckDB dan relatief veel tijd kost. Het verschil in tijd is echter niet zodanig groot dat het doorslaggevend is in de keuze van de #emph[engine]. Dat hangt er veel meer vanaf of data engineers c.q. gebruikers liever met SQL of dataframes werken.

== Transformatie en analyse: geodata
<transformatie-en-analyse-geodata>
Binnen gemeenten wordt veel met geografische data gewerkt, waarvoor met name FME#footnote[#link("https://fme.safe.com/fme-in-action/data-types/gis-location-intelligence/")[FME by Safe Software].] wordt gebruikt. Binnen de voorgestelde open source stack is het mogelijk om met #strong[DuckDB Spatial Extension]#footnote[#link("https://duckdb.org/docs/stable/core_extensions/spatial/overview.html")[DuckDB Spatial Extension]\; zie ook de introductie in de #link("https://duckdb.org/2023/04/28/spatial.html")[blogpost].] binnen een Python notebook geografische analyses te doen. Deze extensie voegt een #NormalTok("GEOMETRY");-datatype en een set ruimtelijke functies (#NormalTok("ST_*");) toe. Via GDAL-integratie leest en schrijft ze tientallen geo-formaten. Voor het uitgangspunt van open standaarden is relevant dat DuckDB hiermee ook #strong[GeoParquet]#footnote[#link("https://geoparquet.org/")[GeoParquet].] ondersteunt, de open standaard voor het opslaan van geodata in het Parquet-bestandsformaat.

Een korte vergelijking (zie onderstaande tabel) tussen DuckDB spatial en GeoPandas laat zien dat er geen overduidelijke winnaar is tussen deze twee. We kunnen voorlopig concluderen dat binnen Python notebooks gewerkt kan worden met geodata. Een volledige vervanging van FME vereist nader onderzoek.

#table(
  columns: (48.75%, 17.5%, 11.25%, 22.5%),
  align: (auto,auto,auto,auto,),
  table.header([Test], [DuckDB spatial], [GeoPandas], [Sneller],),
  table.hline(),
  [Spatial join, 900k objecten], [5 s], [7 s], [DuckDB],
  [Objecten binnen gemeentegrens Rotterdam], [74], [12], [GeoPandas (ca. 6x)],
  [Geheugengebruik], [Lager], [Hoger], [DuckDB],
)
== Opslag, tabelformaat en catalogus
<opslag-tabelformaat-en-catalogus-1>
De opslaglaag van Fabric draait om #strong[OneLake], een organisatiebreed datalake op basis van Azure Data Lake Storage (ADLS). Fabric gebruikt #strong[Apache Parquet] voor de gegevensbestanden en #strong[Delta Lake] als tabelformaat. OneLake biedt daarnaast toegang tot externe opslag via #emph[shortcuts].#footnote[Microsoft Learn, #link("https://learn.microsoft.com/en-us/fabric/onelake/onelake-overview")[What is OneLake?], bijgewerkt 23 augustus 2026.] Binnen Fabric is het niet mogelijk zelf de basis-configuratie van Delta Lake te veranderen. Daarbij moet rekening gehouden worden met het feit dat, afhankelijk van de gekozen werkwijze binnen Fabric, niet alle Delta Lake functies beschikbaar zijn.#footnote[Microsoft Learn, #link("https://learn.microsoft.com/en-us/fabric/fundamentals/delta-lake-interoperability")[Delta Lake table format interoperability], bijgewerkt 7 oktober 2026.]

Voor DuckDB kan de #NormalTok("delta");-extensie worden gebruikt voor het lezen en schrijven naar OneLake. De extensie is gebouwd op de Delta Kernel. Ze leest Delta-tabellen met #NormalTok("delta_scan()");, ondersteunt #emph[deletion vectors] en #emph[time travel] en kan rijen toevoegen met #NormalTok("INSERT INTO");. DuckDB laadt de extensie bij eerste gebruik automatisch. Microsoft noemt #NormalTok("delta_scan"); in Python notebooks als alleen-lezen workaround voor tabellen met #emph[deletion vectors].#footnote[DuckDB, #link("https://duckdb.org/docs/current/core_extensions/delta")[Delta Extension], geraadpleegd oktober 2026; Microsoft Learn, #link("https://learn.microsoft.com/en-us/fabric/fundamentals/delta-lake-interoperability")[Delta Lake table format interoperability], bijgewerkt 7 oktober 2026.] De DuckDB-documentatie meldt een regressie bij Azure OneLake door een wijziging in #NormalTok("delta-kernel-rs");.

polars kan in een Python notebook ook lezen en schrijven met Delta Lake. #NormalTok("read_delta"); laadt een tabel direct, #NormalTok("scan_delta"); leest #emph[lazy] en beide ondersteunen #emph[time travel] via de parameter #NormalTok("version");. polars gebruikt hiervoor delta-rs en leest alleen de bestanden die de transactielog aanwijst.#footnote[Delta Lake, #link("https://delta.io/blog/2022-12-22-reading-delta-lake-tables-polars-dataframe/")[Reading Delta Lake Tables into Polars DataFrames], 22 december 2022. De blog is ouder dan de huidige polars-versies; Microsoft Learn bevestigt dat Python notebooks in Fabric #NormalTok("read_delta"); en #NormalTok("write_delta"); met delta-rs als backend uitvoeren en daardoor dezelfde beperkingen kennen.]

Tevens is overwogen om Apache Iceberg te gebruiken in plaats van Delta Lake. Echter, Microsoft geeft aan dat dit beperkingen heeft voor private links, transactieaantallen en ondersteunde tabelkenmerken.#footnote[Microsoft Learn, #link("https://learn.microsoft.com/en-us/fabric/onelake/onelake-iceberg-tables")[Use Iceberg tables with OneLake].] Zolang binnen Fabric OneLake wordt gewerkt, zien wij geen meerwaarde om voor Apache Iceberg te kiezen. Het is goed om rekening te houden dat de OneLake-API op een aantal punten verschilt van Azure Storage (ADLS).#footnote[Microsoft Learn, #link("https://learn.microsoft.com/en-us/fabric/onelake/onelake-api-parity")[OneLake API parity with Azure Storage].] Omdat OneLake een geïntegreerde, managed service is, worden bijvoorbeeld onder meer rechten en Fabric-items beheerd via Fabric-specifieke voorzieningen. Daarmee is OneLake niet een volledig open tabelformaat en kunnen mogelijk incompatibiliteitsissues ontstaan wanneer een library zoals polars of DuckDB een volwaardige, S3-compliant blob storage API verwacht.

Alles overwegende is het advies om OneLake met Delta Lake als tabelformaat te gebruiken vanwege de goede integratie met Fabric. De impact van een migratie naar een ander tabelformaat (Apache Iceberg, DuckLake) is naar verwachting laag (zie #ref(<sec-discussie-aanbeveling>, supplement: [Hoofdstuk]) voor meer details).

== Publicatie en gebruik
<publicatie-en-gebruik-1>
Voor het ontsluiten van data naar afnemers, zowel intern als extern, biedt Microsoft Fabric verschillende opties. Hierbij is Power BI de meest gebruikte c.q. aanbevolen applicatie. Direct Lake wordt aanbevolen om Power BI te integreren met Delta Lake.#footnote[Microsoft Learn, #link("https://learn.microsoft.com/en-us/fabric/fundamentals/direct-lake-overview")[Direct Lake overview].]

Daarnaast wordt Power BI veel gebruikt door gemeenten voor de zogenaamde semantische laag: KPIs, metrics en rapportages worden in deze laag gedefinieerd en berekend.#footnote[Microsoft Learn, #link("https://learn.microsoft.com/en-us/fabric/fundamentals/building-reports")[Build Power BI Reports with Direct Lake Tables].] Alhoewel Power BI een Microsoft-specifiek product is, is er binnen de industrie een beweging ingezet om te komen tot een open standaard voor de semantische laag, namelijk Apache Ossie.#footnote[#link("https://ossie.apache.org/")[Apache Ossie].] Meer dan vijftig leveranciers hebben zich inmiddels aangesloten bij dit initiatief, dat het makkelijk moet maken om conversies tussen verschillende softwarepakketten te maken. Denk bijvoorbeeld aan de conversie van een semantische laag die in Power BI is gebouwd naar dbt, of andersom.

Arrow Database Connectivity (ADBC)#footnote[#link("https://arrow.apache.org/docs/16.0/format/ADBC.html")[Arrow Database Connectivity]] kan worden gebruikt om de snelheid van Power BI te vergroten. ADBC is een kolom-gebaseerd protocol om de resultaten vanuit een database of lakehouse te versturen naar een applicatie. Door ADBC te gebruiken, kan de hele data processing pijplijn van begin tot eind kolom-gebaseerd worden ingericht, wat de snelheid met soms met een factor 40 kan versnellen., kan

Ook biedt Power BI een goede integratie om te koppelen met een OData API. Het implementeren van een OData interface op Delta Lake vereist echter het nodige ontwikkelwerk. Voor de korte termijn (fase 1) wordt daarom geadviseerd om met de directe Power BI-integratie (Direct Lake) binnen Fabric te werken. In #ref(<sec-discussie-aanbeveling>, supplement: [Hoofdstuk]) wordt dieper ingegaan op een toekomstige migratie naar OData en DCAT.

== Data lineage en observability
<data-lineage-en-observability>
Microsoft Fabric OneLake biedt standaard data lineage functionaliteit.#footnote[Microsoft Learn, #link("https://learn.microsoft.com/en-us/fabric/governance/lineage")[Lineage in Fabric].] Hiermee is lineage op dataset te zien; het geeft geen inzicht in lineage op kolomniveau. Microsoft Purview#footnote[Microsoft Learn, #link("https://learn.microsoft.com/en-us/fabric/governance/microsoft-purview-fabric")[Use Microsoft Purview to protect Microsoft Fabric].] wordt geadviseerd voor extra beveiliging en audits. Zolang met Fabric Data Factory wordt gewerkt als orchestrator, kunnen de gemeenten gebruik maken van de standaard lineage functies in OneLake. Uitgebreidere lineage functies kunnen worden overwogen in fase 2, wanneer de overstap naar een andere orchestrator wordt gemaakt. Verder onderzoek is nodig om te bepalen of inzage in data lineage binnen Fabric verbeterd kan worden door het gebruik van assets met Dagster Core in Python-notebooks.

#pagebreak()
= Discussie en aanbevelingen
<sec-discussie-aanbeveling>
== Groeipad naar een soeverein dataplatform
<groeipad-naar-een-soeverein-dataplatform>
Het onderzoek en de experimenten hebben uitgewezen dat de gemeenten voldoende opties hebben om geleidelijk te bewegen naar een volledig soeverein dataplatform. Gegeven de mogelijkheden, schetsen wij een migratiepad in drie fasen. De migratie van fase 1 naar fase 2 zal met name voor het data team een grote impact hebben. Van fase 2 naar fase 3 is vooral een infrastructurele migratie. In het vorige hoofdstuk is beschreven hoe Microsoft Fabric zoveel als mogelijk leveranciersonafhankelijk ingericht kan worden. In dit hoofdstuk bespreken we de belangrijkste punten per migratiestap.

#wideblock(side: "outer")[
#box(image("images/migratie-matrix.png"))

]


=== Fase 1
#heading(level: 4, outlined: false, numbering: none)[Fabric met zo min mogelijk Microsoft-specifieke code]
<fabric-met-zo-min-mogelijk-microsoft-specifieke-code>
Gebruik OneLake met het Delta Lake tabelformaat in combinatie met open engines zoals DuckDB en polars. Gebruik Fabric Data Factory in combinatie met notebooks en een lichtgewicht orchestrator in de code van de notebooks. Gebruik Power BI voor de semantische laag en rapportages. Documenteer welke Fabric-specifieke API's en configuraties gebruikt worden, zodat bij een toekomstige migratie snel duidelijk is hoe groot de migratielast is.

=== Fase 2
#heading(level: 4, outlined: false, numbering: none)[Volledig open source dataplatform op Azure infrastructuur]
<volledig-open-source-dataplatform-op-azure-infrastructuur>
Gebruik een open source stack zoals SRDP dat wordt gehost op Azure-infrastructuur, met name Azure Kubernetes Service (AKS) en Azure Data Lake Storage Gen2 (ADLS Gen2). Kies een orchestrator die het paradigma van software-defined assets ondersteunt, zoals Dagster of Prefect. Gebruik DuckLake als lakehouse. Bereid de migratie voor middels een technische beproeving, waarin de migratie van dataformaten, transformatielogica en apps wordt getest. De proef moet aantonen wat zonder aanpassing overgezet kan worden. Verplaats data uit OneLake en richt planning, rechten, metadata en beheer opnieuw in waar nodig.

=== Fase 3
#heading(level: 4, outlined: false, numbering: none)[Overstap naar soevereine clouddienst]
<overstap-naar-soevereine-clouddienst>
Selecteer een Nederlandse of Europese provider conform de richtlijnen van de soevereine-clouddienstarchitectuur van de Nederlandse overheid. Test de migratie van AKS naar het nieuwe containerplatform. Inventariseer opslag-API's, identiteit, netwerk, sleutelbeheer, monitoring en overige providergebonden voorzieningen. Ontwerp de Zero Trust Architecture voor beveiliging en toegangsbeheer.

== Migratie naar open source dataplatform
<migratie-naar-open-source-dataplatform>
In fase 2 migreren de gemeenten van Fabric-specifieke SaaS-diensten naar een open source dataplatform. Het platform draait binnen de bestaande Azure-omgeving op containers (AKS) en objectopslag (ADLS Gen2). Hierdoor ontkoppelen de gemeenten de logica van Fabric, zonder de cloudinfrastructuur direct te veranderen.

=== Orchestrator
<orchestrator>
In deze fase wordt een overstap gemaakt naar een orchestrator die het werken met software-defined assets (SDAs) ondersteund. Conform de SRDP architectuur wordt hiervoor Dagster aanbevolen. Dagster scheidt gebruikerscode strikt van de achtergrondprocessen. Het SDA-paradigma leidt afhankelijkheden automatisch af uit functiedefinities in Python. Dit elimineert handmatig DAG-onderhoud en maakt gerichte herberekeningen (#emph[backfilling]) mogelijk. Omdat de transformaties in fase 1 al in pure Python-functies zijn geschreven, blijft pipeline-code direct herbruikbaar. Dagster ondersteunt bovendien standaard OpenLineage en kan in combinatie met Marquez worden gebruikt om op kolomniveau inzage te krijgen in data lineage.

=== Lakehouse
<lakehouse>
In een volledig open source dataplatform zijn gemeenten niet meer gebonden aan de keuze voor Delta Lake als tabelformaat. Apache Iceberg, Apache Hudi, Lance en DuckLake zijn volwassen alternatieven hiervoor. Conform de SRDP architectuur wordt DuckLake aanbevolen. DuckLake slaat data op in standaard Parquet-bestanden op objectopslag. Een relationele database (zoals PostgreSQL) beheert de metadata en transacties. Dit maakt complexe catalogusdiensten overbodig. DuckDB en polars bevragen DuckLake lokaal met hoge snelheid en minimale overhead. De onderliggende Parquet-bestanden blijven ongewijzigd. Migratie vereist slechts registratie in de nieuwe catalogus, zonder bestandsconversie.

=== OData en DCAT
<odata-en-dcat>
Met de invoering van Dagster en DuckLake, kunnen de gemeenten ook een stap zetten om de data op een meer genereike en schaalbare manier te ontsluiten. Daarbij kan worden overwogen om de connectiviteit van Power BI te migreren naar open standaarden: OData v4 voor dataconsumptie, DCAT voor metadata, FastAPI#footnote[#link("https://fastapi.tiangolo.com/")[FastAPI] is een open source Python-framework voor het bouwen van APIs op basis van type hints en OpenAPI.] en Pydantic#footnote[#link("https://docs.pydantic.dev/latest/")[Pydantic] is een open source Python-bibliotheek voor datavalidatie. FastAPI gebruikt pydantic voor validatie van requests en responses.]. OData v4 is een officiële ISO/IEC-standaard.#footnote[ISO/IEC 20802-1:2016 en ISO/IEC 20802-2:2016, Information technology --- Open Data Protocol (OData) v4.0.] Het protocol regelt uniform hoe afnemers data filteren, pagineren en bevragen over HTTP. Power BI verbindt direct met OData via de native connector zonder gateway bij gebruik van organisatieaccounts. FastAPI en Pydantic borgen typeveilige validatie en genereren automatisch OpenAPI-documentatie. Het #NormalTok("$metadata");-document van OData sluit direct aan op de DCAT-standaard. Dit vergemakkelijkt geautomatiseerde opname in data.overheid.nl en het Federatief Datastelsel.

Ten tijde van het schrijven van dit rapport zijn er wisselende berichten over de interoperabiliteit van OData met Power Bi. #NormalTok("$select"); en #NormalTok("$filter"); zouden niet geoptimaliseerd zijn voor column store. Ook kan de pagination zal vertragend werken bij grote sets. Daarnaast staat een REST API aanpak haaks op het gebruik van Arrow Database Connectivity (ADBC): APIs zijn rij-gebaseerd, terwijl het kolom-gebaseerde ADBC gewenst is omwille van snelheid bij grote datasets. Het gebruik van OData zal nader onderzocht moeten worden.

=== Migratiematrix per platformonderdeel
<migratiematrix-per-platformonderdeel>
Onderstaande matrix vormt het afwegingskader voor de overstap naar het open source dataplatform. Het toetst per platformonderdeel de overdraagbaarheid aan harde acceptatiecriteria. Vul deze matrix voor elke kandidaatdoelomgeving in met een verantwoordelijke, bewijsstukken en berekende kosten.

#wideblock(side: "outer")[
#table(
  columns: (17.65%, 23.53%, 29.41%, 29.41%),
  align: (auto,auto,auto,auto,),
  table.header([Onderdeel], [Beoogd hergebruik], [Aandachtspunten], [Acceptatiecriteria],),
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
]


== Migratie naar soevereine clouddienst
<migratie-naar-soevereine-clouddienst>
In fase 3 wordt het gecontaineriseerde dataplatform van Microsoft Azure verhuisd naar een soevereine Nederlandse of Europese provider. Deze overstap sluit aan bij de rijksbrede kaders voor de generieke digitale infrastructuur.#footnote[Programmeringsraad Generieke Digitale Infrastructuur, #link("https://pgdi.nl/groups/view/7d10e3c4-540d-4b20-ac04-d4011a6a90dc/architectuurraad-en-architectuurwerkgroepen/files/e512fb49-e271-4980-8edb-9c740e970c00")[Overheidsbrede Soevereine clouddienst, Het Ontwerp, versie 0.9].] Het doel is volledige juridische en operationele controle over data en infrastructuur.

Het ontwerp van de rijksoverheid onderscheidt drie verschillende leveranciersrollen:

- #strong[Cloud Service Provider (CSP):] levert de fysieke datacenters, netwerken en gevirtualiseerde infrastructuur (#emph[IaaS]). De CSP valt exclusief onder Europese wetgeving. Daardoor ontbreekt blootstelling aan buitenlandse wetgeving zoals de US CLOUD Act.
- #strong[Managed Service Provider (MSP):] beheert het containerplatform (Kubernetes), het netwerk en de operationele monitoring. De MSP borgt continuïteit, back-ups en beveiligingsupdates conform overheidsnormen.
- #strong[Data-as-a-Service (DaaS):] stelt data en dataproducten via open standaarden beschikbaar aan afnemers. Deze laag ontkoppelt het datagebruik van het onderliggende platformbeheer.

De beveiliging van het soevereine platform rust op een #strong[Zero Trust Architecture (ZTA)] conform NCSC-richtlijnen.#footnote[Nationaal Cyber Security Centrum (NCSC), #link("https://www.ncsc.nl")[Architectuurprincipes voor Zero Trust].] Het uitgangspunt luidt: vertrouw geen enkel netwerkverkeer standaard. Elk verzoek tussen componenten vereist expliciete verificatie.

Zo bereiden de gemeenten de overstap naar soevereine IaaS-hosting gefaseerd voor om afhankelijkheid van buitenlandse cloudwetgeving te elimineren. Een Europese provider borgt digitale soevereiniteit en naleving van de AVG. Omdat fase 2 open containers en S3-compatibele opslag gebruikt, blijft transformatiecode ongewijzigd.

Aangezien Europese providers minder kant-en-klare platformdiensten bieden dan Amerikaanse hyperscalers, vraagt dit in de praktijk meer regie en operationele expertise van de MSP. Daarnaast moet rekening worden gehouden met migratiekosten van datatransport (#emph[egress]), herinrichting van infrastructuurscripts en integratietests. Applicatiecode vereist geen aanpassing.

== Overige aanbevelingen
<overige-aanbevelingen>
=== SQL vs.~dataframes
<sql-vs.-dataframes>
Binnen datateams leeft vaak een (levendige) discussie over het gebruik van SQL vs.~dataframes voor het schrijven van de transformatiecode. De ervaring leert dat deze twee manieren van werken prima naast elkaar kunnen bestaan. Moderne Python-datalibraries kunnen inmiddels ook automatisch SQL-code omzetten naar dataframes en vice versa.

De suggestie is om dataframes te gebruiken voor het schrijven van transformaties aan het begin van de pipeline, typisch voor ingest en verwerkingen tot aan silver. Dataframes zijn expressiever en door polars te gebruiken met pydantic v2 als validatie-library kunnen data engineers effectief stabiele pipelines bouwen en fouten uit de data halen.

SQL kan met name gebruikt worden aan het eind van de pipeline, dus bijvoorbeeld voor het berekenen van metrics en maken van datamarts. Dit zijn werkzaamheden die vaak worden uitgevoerd door data-analisten die zijn gewend om met SQL te werken. Het definiëren van datamarts in SQL wordt vaak intuïtiever en makkelijker gevonden. Gebruik SQL voor de semantische laag, in Power BI of dbt.

=== Experimenteren met AI-assisted coding
<experimenteren-met-ai-assisted-coding>
Het gebruik van AI-agents voor het ontwikkelen van software heeft in 2026 een vlucht genomen. Er is inmiddels voldoende bewijs en ervaring dat AI-assisted coding effectief ingezet kan worden voor data engineering. Denk daarbij aan het schrijven van Python-, SQL- en orchestratiecode. Voor de bovengenoemde stack en open source componenten bestaan AI-agents die data engineers en BI-ontwikkelaars ondersteunen bij het ontwikkelen van datapipelines. Daarbij kunnen aanvullende security maatregelen worden genomen zodat de agents uitsluitend met code werken (en niet met de feitelijke data noch persoonsgegevens). Dit opent mogelijkheden om AI-assisted coding veilig in te zetten.

De suggestie is om een pilot te starten, bijvoorbeeld in combinatie met een masterclass, om de ontwikkelsnelheid en codekwaliteit te verhogen.#footnote[De presentatie van de #link("https://www.tue.nl/en/education/professional-education/current-programs/eaisi-academy/programs-for-professionals/masterclasses-data-ai/ai-assisted-coding")[masterclass AI-assisted coding] is als aparte bijlage toegevoegd aan dit rapport.]
