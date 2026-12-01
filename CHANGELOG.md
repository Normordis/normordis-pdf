# Changelog

All notable changes to `normordis-pdf` are documented here.

Format: [Keep a Changelog](https://keepachangelog.com/en/1.1.0/) — versions follow [Semantic Versioning](https://semver.org/).

---

## [Unreleased]

---

## [4.0.0] — 2026-12-01

Versão maior por remoção de API pública (ver «Removed — BREAKING»),
motivada pela eliminação de dependências sem manutenção ou com avisos de
segurança. A partir desta versão a crate é **mantida apenas com
atualizações de segurança**; a migração para `normordis-formats` como
referência exclusiva será feita num projeto novo (ADR-007, que substitui o
ADR-003).

### Removed — BREAKING

- Feature `system-fonts` e as funções públicas que só existiam com ela:
  `DocumentBuilder::fonts_from_system`, `FontRegistry::load_system_fonts`
  e `FontRegistry::from_system`. Migração: registar as fontes
  explicitamente (`font_from_*`); as fontes Liberation embutidas continuam
  disponíveis.
- Feature `hyphenation`. Sem ela, a hifenização não está disponível
  (`hyphenate_word` devolve sempre uma lista vazia) e as palavras longas
  continuam a ser quebradas sem pânico.
- Quem declarar `features = ["system-fonts"]` ou `["hyphenation"]` recebe
  um erro do Cargo ao resolver dependências; retirar a feature da
  declaração.

### Changed

- **Estado de manutenção:** só atualizações de segurança a partir da
  4.0.0; sem funcionalidades novas. O renderizador NDT de layout
  posicionado não será implementado nesta crate: `push_ndt` continua a
  fazer apenas *parsing* e validação. Decisão do responsável — ADR-007.
- `SECURITY.md` passa a indicar as versões suportadas: só a 4.x recebe
  correções de segurança.
- ADR-003 (`normordis-formats` como referência exclusiva a partir da
  4.0.0) passa a `substituída por ADR-007`; os formatos continuam
  definidos pela própria crate.

### Added

- Convenção de proveniência de IA normalizada (autoria Git exclusivamente
  humana; campos `AI assistance:`, `Human decision:`, `AI contribution:` e
  `Human review:`) passa a vigorar em `main`, com `AGENTS.md`, `AI_USAGE.md`,
  `docs/ai-provenance.md`, `docs/git-history-normalization.md` e o mapa de
  SHA `docs/history-commit-map.tsv`. Decisão do responsável: `main` mantém o
  histórico original; o histórico normalizado fica na tag
  `archive/historia-normalizada-2026-09-20`.

- `scripts/bash/ci-local.sh` e `scripts/powershell/ci-local.ps1` reproduzem
  localmente as validações dos workflows CI e veraPDF antes do push,
  incluindo a verificação de que as referências das actions existem e de
  que o job MSRV usa o `rust-version` do `Cargo.toml`. A opção
  `--install-hook`/`-InstallHook` instala um hook Git `pre-push` local.
  Decisão do responsável: script que repete os passos dos workflows com
  `actionlint` opcional, em vez de executar os workflows com `act`.

### Fixed

- Corrigidos os workflows CI: lint válido, verificação de features sem
  erro de opção e veraPDF volta a executar o spike Krilla através do seu
  manifest independente. A validação PDF/A-4f permanece ativa; os avisos
  do Clippy também foram resolvidos.
- Os workflows CI e veraPDF voltam a instalar a toolchain com
  `dtolnay/rust-toolchain@stable`; a referência `@1.100.1` não existe
  nessa action e fazia falhar todos os jobs no arranque. O job MSRV volta
  a usar Rust 1.88, alinhado com o `rust-version` do `Cargo.toml`, e
  verifica o crate publicado com `--locked`.

### Security

- `uuid` fica limitado à série compatível com Rust 1.88.
- A feature opcional `system-fonts` foi removida, juntamente com `fontdb`,
  eliminando a última dependência transitiva de `ttf-parser`.
- Migração do shaping para `harfrust` e das métricas/fontes para `skrifa`,
  removendo `rustybuzz` e `ttf-parser` e as respetivas exclusões
  RUSTSEC-2026-0206 e RUSTSEC-2026-0192.
- A feature opcional `hyphenation` foi removida por não existir substituto
  mantido sem `bincode`; RUSTSEC-2025-0141 deixou de estar excluído.
- A dependência `image` passou a desativar features por omissão e a
  carregar apenas PNG/JPEG, removendo `paste` e os caminhos não usados
  `exr/pulp` e `ravif/rav1e`; RUSTSEC-2024-0436 deixou de estar excluído.
- `chrono` 0.4.45 foi substituído por `time` 0.3 em código direto e
  `lopdf` passou a usar a sua feature `time`, eliminando o aviso
  RUSTSEC-2026-0543 de crate sem manutenção.
- `url` 2.5.8 → 2.5.9, corrigindo RUSTSEC-2026-0592 (*stack overflow*
  em `Url::origin()` para URLs `blob:` profundamente encadeadas).
- `lopdf` 0.39 → 0.45 (dev-dependency do crate e dependência de
  `tools/ndt-tools`): corrige RUSTSEC-2026-0187, *stack overflow* ao
  carregar PDFs com objetos profundamente aninhados. Afetava
  `ndt-tools pdf-inspect` com PDFs de origem externa; sem alterações de
  código.
- `zip` 2 → 9 em `tools/dotx2ndt`: elimina RUSTSEC-2026-0367, -0368 e
  -0369. Não eram exploráveis — o extrator só lê entradas para memória e
  não usa `extract()`. `ZipFile::name()` passou a devolver `Result`;
  entradas com nome ilegível são ignoradas, tal como já acontecia às
  entradas que não se conseguem abrir.

### Decisão

- **Exclusões do `cargo audit` em `.cargo/audit.toml`** (decisão do
  responsável, 2026-10-30, sobre proposta do agente): aceitar os avisos
  *unmaintained* de `bincode`, `paste`, `rustybuzz` e `ttf-parser` até
  serem encontradas alternativas. Só cobre avisos de manutenção, não
  vulnerabilidades. Alternativa apresentada e não escolhida: manter os
  avisos visíveis em cada execução.
  **Substituída nesta versão:** as migrações acima eliminaram essas
  dependências e `.cargo/audit.toml` ficou sem exclusões (`ignore = []`);
  `cargo audit` não reporta avisos.

## [3.0.1] — 2026-09-08

Release essencialmente de documentação e metadados, motivada por uma
verificação externa independente da publicação 3.0.0 em crates.io.
Inclui também a correção de um bug pré-existente na feature `ffi`
(opcional, não é feature por omissão), encontrado como efeito colateral
de validar o MSRV — ver "Fixed" abaixo.

### Fixed

- **`ffi` (feature opcional) não compilava desde a própria 3.0.0**:
  `create_pdf_from_ndt` usava uma API que já não existia
  (`NdtDocument::meta`, `DocumentBuilder::push_boxed`) e chamava
  `template::render` com argumentos do tipo errado. Sem testes sobre
  `ffi.rs`, por isso nunca foi apanhado — a feature não é ligada por
  omissão e a CI existente não compilava com `--all-features`. Corrigido
  para delegar em `DocumentBuilder::push_ndt`, a mesma API pública usada
  em Rust, em vez de reimplementar o pipeline NDT.
- `ffi`: as 3 funções `pub extern "C"` (`generate_pdf_from_json`,
  `free_pdf_result`, `generate_pdf_from_ndt`) desreferenciavam ponteiros
  do chamador sem estarem marcadas `unsafe`, apanhado por
  `cargo clippy --all-features` (`clippy::not_unsafe_ptr_arg_deref`).
  Relevante para quem consome esta crate a partir de .NET, C++ ou outra
  linguagem via FFI: passam a `pub unsafe extern "C"`, cada uma com
  secção `# Safety` documentando o contrato exigido do chamador. Não
  muda a ABI C — `unsafe` é só um marcador ao nível Rust.
- `tests/fonts.rs`: teste sob `#[cfg(feature = "system-fonts")]` usava
  `DocumentBuilder` sem o importar; só aparecia com `--all-features`.
- `SECURITY.md`: URL de `normordis-formats` corrigido para o repositório
  da organização (`github.com/Normordis/`), consistente com o resto da
  documentação.

### Changed

- `description` do crate e README (PT+EN): a claim deixa de colocar
  PAdES ao mesmo nível de PDF/A e PDF/UA-2 (normas verificadas por
  veraPDF na CI); passa a "PAdES-ready signature integration" / "suitable
  for PAdES workflows". Nova secção "Âmbito e limites" na assinatura
  digital explicita o que a crate não faz: emitir certificados, operar
  HSM, validar cadeias de confiança ou certificar um perfil PAdES
  Baseline.
- README (PT+EN): aviso de que `push_ndt` ainda não renderiza layout
  posicionado duplicado junto ao início rápido, além da secção "Formatos
  NORMORDIS" onde já existia.
- README (PT+EN): comentário inline do quick-start sobre o perfil
  `PdfA4Ua2` por omissão passa a remeter para a secção "Conformidade",
  em vez de poder ser lido isoladamente como conformidade combinada já
  validada.
- `docs/architecture/DECISIONS.md` (ADR-005): nota de âmbito explícita —
  o resultado do spike krilla (PDF/A-4f passa veraPDF) valida o spike,
  não o motor de produção `pdf-writer` publicado na 3.0.0.
- `Cargo.toml`: declarado `rust-version = "1.88"` — piso real, apurado
  pelo novo job `msrv` do CI (não 1.85, o piso teórico da edition 2024:
  a crate usa let-chains, estável só desde 1.88, e dependências
  transitivas já pedem 1.86–1.88). Ver ADR-006. O job `msrv` compila o
  crate publicado nessa versão a cada push.

### Origem

Achados 1, 2, 3, 4, 5 e 6 de uma revisão externa da publicação 3.0.0 em
crates.io (link do repositório, claim PAdES, âmbito do spike krilla,
aviso NDT, comentário do perfil por omissão, MSRV em falta), aceites e
aplicados pelo responsável. O bug em `ffi.rs` não vem desse relatório —
foi descoberto ao validar o MSRV com `--all-features`, e a correção foi
autorizada pelo responsável durante esta mesma sessão.

## [3.0.0] — 2026-09-04

### Changed — BREAKING

Renomeação do formato de arquivo interno do motor, que colidia com o **NDF
(NORMORDIS Document Format)** especificado em `normordis-formats`. Eram dois
formatos diferentes com o mesmo nome, sem um único campo em comum: o desta
crate (`ndf: "1.1.0"`, com `origin`/`meta`/`content`/`integrity`/`audit`) e o
NDF-core 1.0.0 da especificação (`ndf_id`/`metadados`/`documento`/`avaliacao`).

Origem: achado `R14` de `docs/reports/READINESS-ASSESSMENT.md` no repositório
`normordis-formats`.

- `NdfDocument` → **`RenderArchive`**; módulo `ndf` → `archive`;
  `template::ndf_pipeline` → `template::archive_pipeline`
- `NdfOrigin`, `NdfMeta`, `NdfMetaNumbering`, `NdfIntegrity`, `NdfAudit`,
  `NdfOutput`, `NdfSignature`, `NdfEmbeddedFont`, `NdfRevision`,
  `NdfRevisionRef`, `NdfRecord`, `NdfRecordStatus`, `NdfRecordSummary`,
  `NdfRegistry`, `NdfFilter` → prefixo `Archive*`
- `parse_ndf`, `verify_ndf`, `render_ndf`, `render_ndf_with_fonts`,
  `render_ndf_prepared_for_signing[_with_fonts]` → `*_archive`
- `NDF_VERSION` → `ARCHIVE_VERSION` (valor inalterado: `"1.1.0"`)
- variantes de erro `Ndf*Error` → `Archive*Error`
- campo serializado `ndf` → `archive`, **com `alias = "ndf"`**: arquivos
  escritos por versões anteriores continuam a ser lidos
- evento de auditoria `signature.ndf.applied` → `signature.archive.applied`,
  também com alias de leitura

`CampoNdf` / `campo_ndf` **mantêm-se**: são construção do NDT 2.0.0 e
referem-se legitimamente ao NDF da especificação.

### Changed

- `description` do crate e cabeçalho de documentação (`src/lib.rs`)
  reformulados: deixam de restringir o alvo a administração pública
  portuguesa e passam a declarar o que a biblioteca garante — conformidade
  PDF/A, PDF/UA-2 e PAdES — para qualquer setor com obrigações legais de
  conformidade documental, com a AP como alvo primário
- README reescrito de raiz (PT + EN), verificado contra o código: tipos
  inexistentes corrigidos, secções novas sobre conformidade, assinatura
  PAdES, formatos NORMORDIS, features Cargo e FFI
- CI: `cargo clippy` passa a correr com `--all-targets`, cobrindo também
  `tests/`, exemplos e benches (antes só cobria `src/`)
- `Cargo.toml` `exclude`: `TODO.md`, `REVIEW.md`, `GENPDF_ANALYSIS.md` e
  `examples/output/*.pdf` deixam de ir no pacote publicado — notas de
  sessão, um relatório desatualizado e ~1,9 MB de PDFs gerados

### Fixed

- rótulos de proprietário corrigidos: NCRTF, NDT e NDF são formatos
  **NORMORDIS**, não NORMAXIS (`src/lib.rs`, `tools/ndt-tools`,
  `tools/dotx2ndt`)
- todas as restantes menções ao *framework* NORMAXIS eliminadas
  (`MANUAL.md`, `MANUAL.en.md`, doc de `framework_version`, nomes de
  ficheiro de saída dos exemplos, cabeçalho de demonstração do exemplo 10)
- versão NDT na documentação do crate corrigida de `v1.3.0` para `v2.0.0`,
  alinhando com `ENGINE_NDT_VERSION`
- `normordis_pdf.h` (cabeçalho C/FFI) estava incompleto: faltava a
  declaração de `generate_pdf_from_ndt`, exportada em `src/ffi.rs` mas
  ausente do header
- 17 lints de clippy em `tests/` e `tools/dotx2ndt/tests/`, nunca antes
  verificados porque a CI não corria com `--all-targets`; nenhuma alteração
  de comportamento

### Added

- `docs/architecture/` — registo cronológico de decisões de arquitetura
  (`DECISIONS.md`), com as quatro primeiras entradas (ADR-001 a ADR-004)
  registadas retroativamente a partir de decisões já tomadas e visíveis no
  histórico
- `AGENTS.md`, `AI_USAGE.md`, `docs/ai-provenance.md`,
  `docs/genai-application-disclosure-template.md` — política de utilização
  de IA generativa e convenção de proveniência em commits, em vigor desde
  2026-09-04 e sem retroatividade, adotadas em preparação da candidatura ao
  NGI Zero (NLnet)

### Removed

- ficheiro `TODO` (checklist de junho, obsoleta, superada por `TODO.md`)

### Nota

O renderizador de layout posicionado do NDT 2.0.0 continua por implementar
(`template::renderer::render_template` devolve erro). Ver achados `R8` e `R15`
em `normordis-formats`.

Esta é a **última versão em que a crate define os formatos por si própria**.
A partir da 4.0.0 o `normordis-pdf` passa a tratar as especificações NDF, NDT
e NCRTF publicadas em `normordis-formats` como referência exclusiva, validando
contra os schemas normativos aí publicados — ver `docs/architecture/`.

---

## [2.5.1] — 2026-05-14

> Entrada registada retroativamente em 2026-09-04: a versão foi publicada em
> crates.io sem entrada no changelog e sem tag git (`v2.5.1` criada sobre o
> commit `0a7a415`). Os nomes abaixo são os desta versão; a 3.0.0 renomeia-os
> para o prefixo `Archive*`.

### Added

- **Registo de documentos NDF** — `NdfRegistry`, `NdfRecord`,
  `NdfRecordStatus` (`active` / `superseded` / `archived`),
  `NdfRecordSummary` e `NdfFilter`: persistência e consulta de arquivos com
  hash SHA-256 do conteúdo.
- **Arquivo NDF autocontido** — `NdfEmbeddedFont` e as variantes
  `render_ndf_with_fonts` / `render_ndf_prepared_for_signing_with_fonts`: o
  arquivo transporta as fontes de que depende, para renderização reproduzível
  fora da máquina de origem.

## [2.5.0] — 2026-05-14

### Added

- **PDF bookmarks / document outline** — `Outline` / `OutlineItem` structs; `DocumentBuilder::outline()` builder; PDF `/Outlines` dict written in `finish()`; headings auto-registered when `outline_headings: true`
- **TOC clickable GoTo links** — TOC entries rendered as `/Link` annotations with `/GoTo` destinations pointing to the target page; `TocEntry::dest_ref` field
- **`InstitutionalHeader::render()`** — standardised institutional page header element with logo slot, entity name, and document reference line
- **`FontFallbackChain`** — new struct (`fonts: Vec<String>`) added to `DocumentStyle.font_fallback`; when the requested font family is not registered the engine walks the chain and uses the first registered name; falls back to the document default if none resolve; emits `eprintln!` warning (never an error)
- **`FontData::from_file(path)`** — standalone constructor that reads a TTF/OTF from disk and validates with `ttf_parser`
- **`FontRegistry::register_file(name, regular, bold?, italic?, bold_italic?)`** — register a font family from file paths into an existing registry
- **`FontRegistry::register_bytes(name, regular, bold?, italic?, bold_italic?)`** — register a font family from `&[u8]` slices
- **`FontRegistry::register_single(name, path)`** / **`register_single_bytes(name, bytes)`** — single-variant shorthand (no bold/italic; falls back to regular)
- **`FontRegistry::try_resolve(name, depth)`** — recursive alias resolution with cycle protection (max 8 hops); returns `Option<&FontVariants>`
- **`FontRegistry::resolve(name)`** — same as `try_resolve` but never returns `None` (falls back to default)
- **`FontRegistry::contains(name)`** — returns `true` if the name is registered directly or via alias
- **`FontRegistry::registered_families()`** — returns `Vec<&str>` of all directly registered family names
- **`FontRegistry::load_dir(dir)`** — scans a directory for TTF/OTF files, groups them into families by variant suffix (`-Regular`, `-Bold`, `-Italic`, `-BoldItalic`), and adds them to the existing registry; returns the count of families added
- **`TextLayoutEngine::default_family_name()`** / **`set_default_family(name)`** — accessors for the engine's current default family; used internally by `Paragraph` for per-paragraph font override
- **`Paragraph::font_family(name)`** — per-paragraph font family override; takes precedence over the named style's `font_family`; the layout engine temporarily uses the resolved family for correct glyph metrics
- **`DocumentBuilder::font_from_file(name, regular, bold?, italic?, bold_italic?)`** — fluent builder method for registering fonts from disk
- **`DocumentBuilder::font_from_bytes(name, regular, bold?, italic?, bold_italic?)`** — fluent builder method for registering fonts from byte slices
- **`DocumentBuilder::fonts_from_dir(dir)`** — fluent builder method that calls `FontRegistry::load_dir`
- **`DocumentBuilder::default_font(name)`** — fluent builder method that sets the document default font family
- **`examples/14_custom_fonts.rs`** — demonstrates `font_from_bytes`, per-paragraph `.font_family()`, and automatic fallback to the fallback chain
- **`examples/15_fonts_from_dir.rs`** — demonstrates `fonts_from_dir` and Word font name aliases
- **`tests/custom_fonts.rs`** — 25 integration tests covering all new font API surface

### Changed

- **Crate renamed** from `normaxis-pdf` to `normordis-pdf`; package, Rust crate name (`normordis_pdf`), and all `use` paths updated across the workspace
- **`DocumentStyle`** gains `font_fallback: FontFallbackChain` field (serde default: `["LiberationSans", "LiberationSerif", "LiberationMono"]`); backwards-compatible via `#[serde(default)]`

### Fixed

- **Widow / orphan control** — `PageFlow` detects when fewer than `min_lines` lines would remain at the bottom of a page and forces a page break before the paragraph

---

## [2.4.1] — 2026-05-08

### Added

- **`pdfuaid` XMP namespace** — `build_xmp_pdfu2()` now emits `pdfuaid:part=2 pdfuaid:rev=2024` in the XMP metadata packet, required for PDF/UA-2 conformance
- **Artifact marking for decorative content** — watermark, header, footer, and decorative rules are wrapped in `/Artifact` marked-content sequences when UA is enabled
- **`LI` → `Lbl` + `LBody` structure** — list items now emit proper PDF/UA-2 sub-structure (`/Lbl` for the bullet/number, `/LBody` for the text content)

### Fixed

- **`InvalidRootTag("P")`** validation error — `StructureTree` root is now always `/Document`; was emitting `/P` when the first flow element was a paragraph

---

## [2.4.0] — 2026-05-06

### Added

- **`PdfStandard::PdfUa2`** — ISO 14289-2:2024 accessibility standard; standalone (does not imply PDF/A)
- **`AccessibilityConfig`** — `{ enabled: bool, lang: String }`; attached via `DocumentBuilder::accessibility()`; auto-enabled when `standard(PdfUa2)` is set
- **`StructureTree`** — event-driven structure tree builder: `begin_group`, `end_group`, `tag_content`; emits `/StructTreeRoot` and `/ParentTree` in `finish()`
- **`StructTag`** — 37 PDF role variants (`Document`, `H1`–`H6`, `P`, `L`, `LI`, `Table`, `TH`, `TD`, `Figure`, `Artifact`, …) with `Serialize` + `Deserialize`
- **`UaValidator`** — validates the structure tree before serialisation; reports warnings for missing `Alt` text on figures, empty headings, etc.
- **Tagged elements** — `Section` (H1–H6), `Paragraph` (P), `BulletList` / `OrderedList` / `CheckList` (L / LI), `Table` (Table / THead / TBody / TR / TH / TD), `ImageElement` (Figure), header / footer / watermark (Artifact), `FixedTextBox` / `FixedImageBox` (configurable role)
- **`FixedBox::ua_role` / `ua_alt`** — serde fields + `.role()` / `.alt()` builder methods for fixed-position elements
- **NDF 1.1.0 pipeline** — `compile_ndt()`, `render_ndf()`, `parse_ndf()`, `verify_ndf()`, `NdfDocument`, `NdfIntegrity` (SHA-256 / JCS), `NdfRevision`
- **JCS canonical JSON** — `jcs::canonicalise()` with UTF-16 key ordering; requires `serde_json` feature `preserve_order`
- **NCRTF 1.3.0 fixes** — `MarkValue::SmallCaps`, `MarkValue::UnderlineColor`, `MarkValue::StrikethroughColor`, `ParagraphBlock::style`, `TextNode::opentype_features`
- **`NdtOutput::accessibility`** — optional `AccessibilityConfig` in NDT 2.0 `output` block; `"pdf_ua2"` standard key
- **`examples/13_accessibility.rs`** — full PDF/UA-2 example
- **`tests/v210_accessibility.rs`** — 34 tests; **`tests/formats.rs`** — 42 NDF tests

### Changed

- `serde_json` overridden with `features = ["preserve_order"]` for JCS canonical key ordering
- `ENGINE_NDT_VERSION` bumped to `"2.1.0"`; version check accepts `template_major ≤ engine_major`
- `NormaxisPdfError` gains `NdfIntegrityError`, `NdfAuditError`, `NdfRevisionError`, `NdfCompileError`, `AccessibilityError`, `SerdeError` variants

---

## [2.3.0] — 2026-05-05

### Added

- **Digital signature two-phase API** — `DocumentBuilder::render_prepared_for_signing(opts)` returns a `PreparedPdf`; `PreparedPdf::embed_signature(pkcs7_der)` splices the PKCS#7 DER blob in-place
- **`SignatureOptions`** — `{ reason, location, reserved_bytes }`; defaults: "Assinado digitalmente", "Portugal", 8192
- **`PreparedPdf`** — `bytes_to_sign()`, `byte_range() -> (u64, u64, u64, u64)`, `embed_signature(pkcs7_der)`
- **ByteRange placeholder** — `[0 1111111111 1222222222 1333333333]` (36 bytes, space-padded); patched in-place after render
- **`SignatureConfig`** / **`SignatureField`** — higher-level config with visual field geometry; `DocumentBuilder::sign(config)` → `SigningBuilder`
- **`sign_pdf(prepared, config, pkcs7_der)`** — public convenience function
- **`tests/v230_signing.rs`** — signing test suite

---

## [2.2.0] — 2026-05-05

### Added

- **PDF/A-1b conformance** (`PdfStandard::PdfA1b`) — opt-in via `DocumentBuilder::standard(PdfStandard::PdfA1b)` or `.pdfa()` alias
- **XMP metadata packet** — `build_xmp_pdfa(title, part)` emits `pdfaid:part` / `pdfaid:conformance=B`; embedded as `/Metadata` stream on the catalog
- **sRGB ICC OutputIntent** — `srgb_icc_output_intent()` writes the sRGB v2 ICC profile as `/OutputIntent` (required by PDF/A)
- **`PdfStandard::PdfA2b`** — ISO 19005-2; same XMP/sRGB path with `part=2`
- **`DocumentBuilder::pdfa()`** kept as alias for `standard(PdfStandard::PdfA1b)`
- **`tests/v200_compliance.rs`** — 44 compliance tests

### Changed

- `Document.pdfa: bool` replaced by `Document.standard: PdfStandard`

---

## [2.1.1] — 2026-05-01

### Fixed

- **PDF object ordering for Adobe Acrobat** — content streams and font objects now written in separate `Chunk`s; fixes "file does not begin with '%PDF-'" error in Acrobat when opening subsetted PDFs

---

## [2.1.0] — 2026-05-01

### Added

- **pdf-writer 0.12 backend** (Eixo A) — complete replacement of printpdf with pdf-writer (same backend as Typst); `PdfWriterBackend` implements `PdfBackend` trait; low-level Op-based content streams replaced by `Content` builder API
- **Font subsetting** (Eixo B) — `subsetter 0.2.3` + `GlyphRemapper`; per-page glyph tracking via `GlyphUsageTracker`; `CIDToGIDMap` stream; `ToUnicode` CMap generated from BMP scan (U+0020–U+024F + punctuation); ~97% file size reduction
- **`subset_font(bytes, used_glyphs)`** — public free function in `backend::pdf_writer_backend`
- **`to_cff_if_possible(bytes)`** — extracts CFF table from OTF if present
- **`generate_to_unicode_cmap(bytes, used_glyphs)`** — real reverse GID→Unicode CMap
- **`PdfBackend` trait** — `embed_font`, `new_page`, `draw_text`, `draw_text_rotated`, `set_opacity`, `reset_opacity`, `begin_tagged_content`, `end_tagged_content`, `begin_artifact_content`, `write_structure_tree`, `finish`
- **Eixo E (real ExtGState opacity)** — `set_opacity(f64)` / `reset_opacity()` use PDF ExtGState; `opacity_gs: HashMap<u8, Ref>` cache in backend; watermark uses real opacity instead of color simulation
- **Eixo F (`TraceabilityMetadata`)** — `SecurityClassification { Public, Internal, Confidential, Reserved }`, `TraceabilityMetadata`; `DocumentBuilder::traceability(meta)`; auto-watermark when classification is non-Public
- **NDT 2.0.0 `output` + `signature` fields** — `NdtOutput`, `NdtSignature`, `NdtSignatureField` in template model; `push_ndt()` wires `output.standard` → `PdfStandard`, `output.compression` → `CompressionLevel`, `output.classification` → `TraceabilityMetadata`
- **`pub const PDF_BACKEND: &str = "pdf-writer"`** exported from `lib.rs`
- **`examples/12_compliance.rs`** — PDF/A-1b + traceability + NDT 2.0 output
- **379 tests**, 0 failures

### Changed

- `ENGINE_NDT_VERSION` bumped to `"2.0.0"`; version check accepts `template_major ≤ engine_major`

---

## [1.5.1] — 2026-04-30

### Added

- **`lopdf` compression pipeline** — post-processes the raw PDF bytes through lopdf's compression pass; reduces typical output from ~831 KB to ~280 KB (~66%)
- **`ndt-tools pdf-inspect` subcommand** — inspects a PDF file and reports object count, page count, embedded fonts, and compression status

---

## [1.5.0] — 2026-04-30

### Added

- **Footnotes** — `FootnoteRef` inline node in NCRTF; `FootnoteAccumulator` collects refs per page and renders them in a ruled section at the bottom of each page
- **TOC two-pass layout** — `collect_toc_entries_pass()` estimates section positions before the main render so the TOC has accurate page numbers
- **AcroForm visual placeholders** — `SignaturePlaceholder` element draws a visible dashed rectangle for signature fields; written to `/AcroForm` in the catalog
- **Nested tables** — `TableCell` content accepts another `Table` as a cell element
- **Liberation Serif** and **Liberation Mono** embedded at compile time (joining Liberation Sans)
- **`hyphenation` feature flag** — optional; embeds `hyphenation 0.8` with `embed_all` language data when enabled; plugs into `TextLayoutEngine`

### Changed

- `NDT_VERSION` bumped to `"1.5.0"`; `NCRTF_VERSION` bumped to `"1.2.0"`

---

## [1.4.1] — 2026-04-29

### Added

- **`compat_mode` in `NdtMeta`** — `Option<String>` field; when set to `"1.0"` the engine relaxes version checks for legacy templates

### Fixed

- **`dotx2ndt` phantom paragraph suppression** — trailing empty paragraphs generated by Word's style definitions no longer appear in the NDT skeleton output

---

## [1.4.0] — 2026-04-29

### Added

- **Knuth-Plass line breaking** — `TextLayoutEngine` upgraded from greedy wrapping to the full TeX Knuth-Plass algorithm via `rustybuzz 0.20`; better justification, fewer rivers
- **`TextDecoration`** — per-run decorations: `Underline`, `Strikethrough`, `Highlight(color)`, `Superscript`, `Subscript`, `SmallCaps`; rendered in `draw_text` for all backends
- **`ParagraphBorder`** — box or side borders around a `Paragraph` block; configurable line width, color, and padding
- **`SectionBreak`** — flow element that forces a page break and optionally resets the page counter
- **`ndt-tools` CLI v0.1.0** — standalone binary crate (`tools/ndt-tools`): `validate`, `render`, `inspect` subcommands

### Changed

- `rustybuzz` replaces ad-hoc glyph advance measurement; glyph metrics are now shaped correctly for complex scripts
- `NDT_VERSION` bumped to `"1.4.0"`

---

## [1.3.1] — 2026-04-28

### Added

- **Libertinus Serif** embedded as the default body font (replaces Liberation Sans as default); Liberation Sans retained for UI / sans-serif use

### Fixed

- **Word-join bug with Portuguese characters** — `TextLayoutEngine` was splitting words at `ã`, `ç`, `é`, and other non-ASCII letters when measuring break opportunities; fixed by using Unicode word-boundary rules instead of ASCII whitespace detection

---

## [1.3.0] — 2026-04-26

### Added

- **Named styles** — `NamedStyle` struct with optional fields; style inheritance chain via `extends`; cycle detection returns `StyleCycleError`; unknown name returns `UnknownStyle`
- **7 built-in styles** — `normal`, `heading_1`, `heading_2`, `heading_3`, `caption`, `table_header`, `table_body`; accessible without declaring in `DocumentStyle.named_styles`
- **`StyleResolver`** — resolves a named style to a fully-populated `ResolvedStyle` (no `Option` fields); `StyleResolver::new(styles, doc_style).resolve("name")`
- **`DocumentStyle.named_styles`** — `HashMap<String, NamedStyle>` for user-defined styles; user styles override built-ins with the same name
- **`Paragraph` — named style support** — `.style("caption")` builder method; `style_ref` field; resolved values used as defaults for `font_size`, `bold`, `italic`, `alignment`, `indent_*`, `space_before/after`
- **`space_before_mm` / `space_after_mm`** — per-paragraph spacing in mm; suppressed at top of page (matching Word behaviour); builder methods `.space_before(mm)` and `.space_after(mm)`
- **Tab stops** — `TabStop { position_mm, alignment, leader }` with factory methods `.left()`, `.right()`, `.center()`, `.decimal()`, `.with_leader(char)`; `TabStopAlign { Left, Right, Center, Decimal }`; added to `Paragraph` via `.tab_stop(stop)` builder; `\t` characters in `TextRun` text are processed by the layout engine
- **`PageFlow::is_top_of_page()`** — returns `true` when cursor is within 0.5 mm of the top margin; used to suppress `space_before`
- **`Section` — named style support** — `.style("heading_1")` builder method; `style_ref` field; defaults to `heading_1/2/3` built-ins by level
- **`TableStyle`** — named table style struct with `outer_border`, `inner_border`, `header_background`, `stripe_color`; factory methods `TableStyle::grid()`, `.bordered()`, `.striped()`, `.plain()`
- **`CellPadding`** — per-edge cell insets `{ top_mm, bottom_mm, left_mm, right_mm }`; default 1/1/2/2 mm; factory methods `.uniform(mm)`, `.horizontal_vertical(h, v)`; `TableCell.padding` field; `.padding(p)` builder method
- **`Table::with_table_style()`** — builder method to apply a `TableStyle`
- **Example `07_named_styles`** — demonstrates all v1.3.0 features
- **30 new tests** in `tests/v130_styles.rs`
- **`tools/dotx2ndt`** — CLI tool that extracts Word `.dotx` style definitions and generates an NDT-compatible named-styles JSON skeleton

### Changed

- `TextLayoutEngine::layout_runs` gains a `tab_stops: &[TabStop]` parameter; all internal callers pass `&[]` — no behaviour change for existing code
- `Section::render` now uses `StyleResolver` instead of hardcoded level-based sizing; output is visually identical for the default built-in styles
- `NDT_VERSION` bumped to `"1.3.0"`; `NCRTF_VERSION` bumped to `"1.1.0"`

---

## [1.2.0] — 2026-04-26

### Added

- **Table pagination** — tables spanning multiple pages no longer silently truncate rows; header rows are re-printed on each continuation page
- **List pagination** — `BulletList`, `OrderedList`, and `CheckList` span multiple pages correctly
- **Kerning** — optional pair kerning via `ab_glyph`; enable with feature flag `kerning`
- **`col_span` / `row_span`** in `TableCell` — merged-header tables; builder methods `.col_span(n)` and `.row_span(n)`
- **Z-index for Fixed Box** — `FixedBox::z_index: i32` (default 0); higher z-index renders on top; sorted before each page flush
- **Character spacing** — `TextRun::letter_spacing_mm: f64` (default 0.0); added to glyph-advance measurement and line wrapping
- **Per-cell borders** — `CellBorders`, `CellBorder`, `BorderLineStyle` (Solid / Dashed / Dotted / None) per table cell edge
- **Paragraph indentation** — `indent_left_mm`, `indent_right_mm`, `indent_first_line_mm`; builder methods `.indent_left()`, `.indent_right()`, `.indent_first_line()`
- **`TextAlign::Right`** reintroduced — right-aligned dates, numeric columns, letter headings; no breaking changes
- **`RenderResult`** — `Element::render` now returns `crate::Result<RenderResult>` with `has_more` flag; enables multi-page element continuation
- **`TableBuilder`** — fluent builder via `Table::builder()` with `header_row()`, `row()`, `stripe()`, `col_widths()`, `build()`
- **Example `06_advanced_layout`** — demonstrates all v1.2.0 features (indentation, Right alignment, col_span, multi-page table and list)
- **25 new tests** in `tests/v120_advanced.rs` covering all feature areas

### Fixed

- **`Paragraph::estimated_height_mm`** — replaced hardcoded `10.0` with character-width heuristic based on actual font size and content length

### Changed

- `Element::render` signature: `fn render(&self, ctx: &mut RenderContext) -> crate::Result<RenderResult>` (was `-> crate::Result<()>`); all simple elements return `RenderResult::done()` — no behaviour change
- `NDT_VERSION` bumped to `"1.2.0"` (backwards compatible with 1.0.0 and 1.1.0)

---

## [1.1.0] — 2026-04-25

### Added

- **`SectionedHeader`** — per-page-type institutional headers (`first_page`, `odd_pages`, `even_pages`) via `DocumentBuilder::sectioned_header()`
- **`SectionedFooter`** — per-page-type footers (`first_page`, `odd_pages`, `even_pages`) via `DocumentBuilder::sectioned_footer()`; `all_pages()` convenience builder
- **`PageFooter` text columns** — `.left()`, `.center()`, `.right()` builder methods; all columns accept runtime fields; separator line and column layout now rendered
- **`RowHeight` enum** — `Auto` / `AtLeast(f64)` / `Exact(f64)` row height control for `TableRow`; builder methods `height_exact()` and `height_at_least()`
- **`TableRow` / `TableCell` types** — `TableRow::plain(Vec<String>)` for simple construction; `TableRow::new(Vec<TableCell>)` for rich construction
- **Runtime calculated fields** — `{{page}}`, `{{total_pages}}`, `{{today}}`, `{{now}}` resolved in all footer text columns via `RuntimeContext` and `resolve_runtime_fields()`
- **`Watermark` struct** — diagonal text watermark on every page via `DocumentBuilder::watermark()`; configurable `text`, `opacity`, `color`, `font_size`, `angle_deg`
- **Two-pass page count** — `render_to_bytes` now estimates total pages before the main render so `{{total_pages}}` is accurate
- **`RenderContext` page tracking** — `page_number` and `total_pages` fields propagated to all elements
- **Example `05_fidelity`** — demonstrates all v1.1.0 features (sectioned header/footer, watermark, exact row heights, runtime fields)
- **13 new tests** in `tests/v110_fidelity.rs` covering all five feature areas

### Changed

- `Table::new` rows parameter changed from `Vec<Vec<String>>` to `Vec<TableRow>` — use `TableRow::plain()` for migration
- `NDT_VERSION` bumped to `"1.1.0"` (`ENGINE_NDT_VERSION` constant)
- `chrono` added as a workspace dependency (used by `RuntimeContext` for date/time fields)

---

## [1.0.0] — 2026-04-25

First stable release. API is considered stable from this version onwards.

### Added

- **NDT v1.0.0 template engine** (`src/template/`) — parse, validate, resolve, and render JSON-driven document templates with 16 body element types
  - `BodyElement` enum: `Paragraph`, `Heading`, `RichText`, `Table`, `List`, `Image`, `Spacer`, `HorizontalRule`, `PageBreak`, `FixedText`, `FixedImage`, `FixedLine`, `FixedBox`, `ZoneRef`, `Conditional`, `Repeat`, `Include`
  - `ConditionalElement` with operators: `exists`, `empty`, `eq`, `neq`, `gt`, `lt`
  - `RepeatElement` for list-driven repetition
  - Nested key resolution (`obj.field` syntax in data)
  - Placeholder type validation (`string`, `ncrtf`)
  - `TemplateError` enum with 8 variants for structured error reporting
- **`DocumentBuilder::push_ndt(template, data)`** — renders an NDT template into the document builder pipeline
- **`DocumentBuilder::push_ncrtf(json)`** — renders NCRTF rich text directly
- **Liberation Sans fonts** embedded at compile time (Regular, Bold, Italic, Bold Italic) — no system fonts required
- **`ab_glyph` integration** — real glyph advance-width metrics for accurate text layout
- **`Orientation` enum** (`Portrait` / `Landscape`) added to `DocumentStyle`
- **`elements::fixed` module** — unified re-export for all fixed-position element types (`FixedTextBox`, `FixedImageBox`, `FixedLineElement`, `VerticalAlign`, `ImageFit`)
- **`ListItem` type alias** for `ListItemElement`
- **Version constants**: `VERSION`, `NDT_VERSION`, `NCRTF_VERSION` available from crate root
- **4 runnable examples** with matching NDT templates:
  - `01_basic_document` — flow document
  - `02_ncrtf_document` — NCRTF rich text
  - `03_ndt_template` — NDT template with runtime data
  - `04_mixed_layout` — flow + fixed box (office letter)
- **4 bundled NDT templates**: `relatorio-simples`, `oficio-nacional`, `certidao-generica`, `formulario-generico`
- Comprehensive crate-level doc comments with Quick Start and NDT examples

### Changed

- `TextAlign` (canonical enum) replaces the previous split `Alignment` (layout) + `TextAlignment` (paragraph/fixed) — all public APIs now use `TextAlign`
- `TextLayoutEngine` methods now take `&FontRegistry` as first parameter, eliminating self-referential struct issues
- `FontRegistry` implements `Default` and embeds Liberation Sans automatically
- `FontVariant` implements `Clone` via re-parsing from stored bytes
- `NormaxisPdfError` gains a `Template(String)` variant
- Crate version is now managed independently (`version = "1.0.0"`) rather than inheriting workspace version
- Publication metadata added to `Cargo.toml` (repository, keywords, categories, description)

### Removed

- `Alignment` enum (replaced by `TextAlign`)
- `TextAlignment` enum (replaced by `TextAlign`)
- Local `TextAlign` in `richtext::model` (consolidated into `layout::TextAlign`)

---

## [0.7.0] — 2026-04-24

### Added

- `FixedBox` layout type with `OverflowPolicy::Shrink` (auto-reduce font size to fit)
- `VerticalAlign` for fixed text boxes (Top / Middle / Bottom)
- `BorderStyle` / `BoxBorder` for table and fixed box borders
- `PageFlow` struct for cursor and page management

---

## [0.6.0] — 2026-04-24

### Added

- NCRTF v1.0 parser (`push_ncrtf`) with inline marks (bold, italic, underline, strikethrough, code)
- `RichText` flow element
- `TextRun` / `AppliedStyle` types for styled inline text

---

## [0.5.0] — 2026-04-24

### Added

- `Table` flow element with configurable headers, rows, and column widths
- `List` flow element (bullet / ordered / checklist) with `ListItem` / `ListItemElement`

---

## [0.4.0] — 2026-04-24

### Added

- `FixedTextBox`, `FixedImageBox`, `FixedLineElement` for absolute-coordinate positioning
- Mixed layout mode (flow + fixed in one document)

---

## [0.3.0] — 2026-04-23

### Added

- `TextLayoutEngine` with real glyph metrics via `FontRegistry`
- Word-wrap, line-break, and justification logic
- `LayoutResult` / `LineBox` / `LineSegment` types

---

## [0.2.0] — 2026-04-23

### Added

- `FontRegistry` with `FontFamily` / `FontVariant`
- TTF loading via `printpdf` + `ab_glyph` glyph advance metrics

---

## [0.1.0] — 2026-04-22

### Added

- Initial scaffold: `DocumentBuilder`, `Document`, `PageLayout`
- `Paragraph`, `Section` (heading), `Spacer`, `PageBreak`, `HorizontalRule` flow elements
- `DocumentStyle` with `PageSize`, `RgbColor`
- printpdf 0.9 Op-based renderer
