# w3c-png

Use this package when you need the pixel data of a PNG file as bytes, or need to write pixel data as a PNG file that says what its samples mean.

Class: standard.

Licence: AGPL 3.0 only, or the [commercial licence](https://rule.codes/licence), from €1,000 a year.

## Install

- `.package(url: "https://github.com/rule-codes/w3c-png", branch: "main")`
- `.product(name: "W3C PNG", package: "w3c-png")`

Module `Either` here has the same name as the one of pointfreeco/swift-prelude; to use both, write:

`.product(name: "Either", package: "swift-prelude", moduleAliases: ["Either": "PointFreeEither"])`

Module `Lazy` here has the same name as the one of guillermomuntaner/Burritos; to use both, write:

`.product(name: "Burritos", package: "Burritos", moduleAliases: ["Lazy": "BurritosLazy"])`

Module `Storage` here has the same name as the one of supabase/supabase-swift; to use both, write:

`.product(name: "Storage", package: "supabase-swift", moduleAliases: ["Storage": "SupabaseStorage"])`

Module `Tagged` here has the same name as the one of pointfreeco/swift-tagged; to use both, write:

`.product(name: "Tagged", package: "swift-tagged", moduleAliases: ["Tagged": "PointFreeTagged"])`

## Products

- `W3C PNG` (library)

## Platforms

- macOS 27
- iOS 27
- tvOS 27
- watchOS 27
- visionOS 27

## Interface

### W3C_PNG

- `W3C.PNG` (enum)
- `W3C.PNG.Background` (enum)
- `W3C.PNG.CICP` (struct)
- `W3C.PNG.CICP.Range` (enum)
- `W3C.PNG.Chromaticities` (struct)
- `W3C.PNG.Chromaticities.Point` (struct)
- `W3C.PNG.Chunk` (struct)
- `W3C.PNG.Chunk.Kind` (struct)
- `W3C.PNG.ColorType` (enum)
- `W3C.PNG.Conversion` (enum)
- `W3C.PNG.Conversion.Error` (enum)
- `W3C.PNG.Decoder` (struct)
- `W3C.PNG.Decoder.Event` (enum)
- `W3C.PNG.Encoder` (struct)
- `W3C.PNG.Exif` (struct)
- `W3C.PNG.Filter` (enum)
- `W3C.PNG.Filter.Selection` (enum)
- `W3C.PNG.Gamma` (struct)
- `W3C.PNG.GrayscaleAlpha` (struct)
- `W3C.PNG.Header` (struct)
- `W3C.PNG.Histogram` (struct)
- `W3C.PNG.ICCProfile` (struct)
- `W3C.PNG.Image` (struct)
- `W3C.PNG.Image.Error` (enum)
- `W3C.PNG.Intent` (enum)
- `W3C.PNG.Interlacing` (enum)
- `W3C.PNG.Keyword` (struct)
- `W3C.PNG.Limit` (struct)
- `W3C.PNG.Metadata` (struct)
- `W3C.PNG.Metadata.Unrecognized` (struct)
- `W3C.PNG.Metadata.Unrecognized.Position` (enum)
- `W3C.PNG.PaletteEntry` (struct)
- `W3C.PNG.ParseError` (enum)
- `W3C.PNG.Pass` (struct)
- `W3C.PNG.PixelDensity` (struct)
- `W3C.PNG.PixelDensity.Unit` (enum)
- `W3C.PNG.RGBA` (struct)
- `W3C.PNG.Row` (struct)
- `W3C.PNG.Sample` (protocol)
- `W3C.PNG.SignificantBits` (enum)
- `W3C.PNG.SuggestedPalette` (struct)
- `W3C.PNG.SuggestedPalette.Depth` (enum)
- `W3C.PNG.SuggestedPalette.Entry` (struct)
- `W3C.PNG.Text` (struct)
- `W3C.PNG.Text.Compression` (enum)
- `W3C.PNG.Text.Form` (enum)
- `W3C.PNG.Text.Language` (struct)
- `W3C.PNG.Time` (struct)
- `W3C.PNG.Transparency` (enum)
