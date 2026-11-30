import VersoManual
import Spec

/-! Writes the specification as a single web page. Run through `build.sh`. -/
open Verso.Genre Manual

def site := "https://nakanoasaservice.github.io/uuid58/"
def repository := "https://github.com/nakanoasaservice/uuid58"

def description :=
  "The uuid58 specification, checked by Lean: how a UUID is encoded as a fixed " ++
  "22-character Base58 string and decoded back, which inputs are accepted, the error " ++
  "kinds, and the shared test vectors every implementation passes."

def config : RenderConfig where
  emitTeX := false
  emitHtmlSingle := .immediately
  emitHtmlMulti := .no
  sourceLink := some (repository ++ "/blob/main/spec/Spec.lean")
  issueLink := some (repository ++ "/issues")
  -- The page is published next to the home page of the site.
  logo := some "../favicon.svg"
  logoLink := some "../"
  extraHead := #[
    html%{<meta name="description" content={description}/>},
    html%{<link rel="canonical" href={site ++ "spec/"}/>},
    html%{<link rel="alternate" type="text/markdown" href="index.md"/>},
    html%{<link rel="icon" href="../favicon.svg" type="image/svg+xml"/>},
    html%{<meta property="og:title" content="uuid58 Specification"/>},
    html%{<meta property="og:description" content={description}/>},
    html%{<meta property="og:url" content={site ++ "spec/"}/>},
    html%{<meta property="og:type" content="article"/>},
    html%{<meta property="og:image" content={site ++ "og.png"}/>}
  ]

def main := manualMain (%doc Spec) (config := config)
