import { lazy, Suspense } from "react"
import { useState } from "react"
import { useMutation } from "@tanstack/react-query"
import { ScanBarcode, Camera as CameraIcon, Search, Globe, ArrowLeft } from "lucide-react"
import { useNavigate, useLocation } from "react-router-dom"
import { api, type ApiError } from "../api/client"
import { Failure } from "../api/Failure"
import { useAccount } from "../auth/session"
import { keys, type Nutrition } from "../diary/model"
import { Dialog, Field, Button } from "../ui/controls"
import { LabelValues } from "./Preview"
import type { Food } from "./food"
import { barcodeError } from "./barcodeCheck"

const Camera = lazy(() => import("./Camera").then((m) => ({ default: m.Camera })))
type Suggestion = {
  name?: string
  brands?: string
  nutrition_data_per?: string
  nutriments: Record<string, number>
}
type Result =
  | { status: "local"; item: Food }
  | { status: "not_found" | "unavailable" }
  | { status: "suggestion"; source: string; source_url: string; suggestion: Suggestion }
const mapping = {
  calories: "energy-kcal",
  carbohydrate: "carbohydrates",
  protein: "proteins",
  fat: "fat",
  salt: "salt",
}
function values(item: Suggestion) {
  return Object.fromEntries(
    keys.map((k) => [k, item.nutriments[mapping[k] + "_100g"] ?? null]),
  ) as Nutrition
}

export function Barcode({ text }: { text: string }) {
  const [open, set] = useState(false)
  return (
    <>
      <Button
        className="plain"
        aria-label="Scan or look up barcode"
        title="Scan or look up barcode"
        onClick={() => set(true)}
      >
        <ScanBarcode size={21} /> Scan
      </Button>
      {open && <Lookup initial={/^\d+$/.test(text) ? text : ""} close={() => set(false)} />}
    </>
  )
}

function Lookup({ initial, close }: { initial: string; close: () => void }) {
  const user = useAccount()
  const navigate = useNavigate()
  const { search } = useLocation()
  const [scanning, scan] = useState(false)
  const [code, setCode] = useState(initial)
  const [checked, verify] = useState(false)
  const [attempted, attempt] = useState(false)
  const lookup = useMutation<Result, ApiError, { external: boolean; barcode: string }>({
    mutationFn: ({ external, barcode }) =>
      api("items/barcode_lookup?barcode=" + barcode + (external ? "&external=true" : "")),
  })
  const error = barcodeError(code)
  function check(external = false, barcode = code) {
    attempt(true)
    if (barcodeError(barcode) || lookup.isPending) return
    scan(false)
    lookup.mutate(
      { external, barcode },
      {
        onSuccess: (result) => {
          if (result.status === "local") {
            close()
            void navigate("/foods/" + result.item.id + search)
          }
        },
      },
    )
  }
  function change(value: string) {
    scan(false)
    setCode(value.trim())
    lookup.reset()
    attempt(false)
    verify(false)
  }
  const result = lookup.data
  const suggested = result?.status === "suggestion" ? result.suggestion : undefined
  const basis = suggested?.nutrition_data_per?.toLowerCase().replaceAll(" ", "")
  const unit = basis === "100ml" ? "ml" : "g"
  const label = suggested && values(suggested)
  const hasLabel = label && keys.some((key) => label[key] != null)
  function draft() {
    const defaults = {
      barcode: code,
      name: suggested?.name,
      ...(hasLabel &&
        checked &&
        Object.fromEntries(keys.map((k) => [k + "_per_100" + unit, label[k]]))),
    }
    close()
    void navigate("/foods/new" + search, { state: { draft: defaults, owner: user.id } })
  }
  return (
    <Dialog title="Find by barcode" close={close}>
      <div className="stack">
        <form
          className="stack"
          onSubmit={(e) => {
            e.preventDefault()
            if (!result) check()
          }}
        >
          <Field
            label="Product barcode"
            inputMode="numeric"
            autoComplete="off"
            disabled={lookup.isPending}
            value={code}
            error={attempted ? error : undefined}
            hint="Enter all 8, 12, 13 or 14 digits, including any leading zeros."
            onChange={(e) => change(e.target.value)}
          />
          {!result && (
            <Button
              icon={Search}
              type="submit"
              className={code ? "" : "soft"}
              disabled={lookup.isPending}
            >
              {lookup.isPending ? "Looking up…" : "Find in catalog"}
            </Button>
          )}
        </form>
        {scanning ? (
          <Suspense
            fallback={
              <Button className="plain" onClick={() => scan(false)}>
                Cancel scan
              </Button>
            }
          >
            <Camera
              found={(value) => {
                change(value)
                check(false, value)
              }}
              cancel={() => scan(false)}
            />
          </Suspense>
        ) : (
          !result &&
          !lookup.isPending && (
            <div className="stack">
              <small>
                Use the camera to read a package barcode on this device. No images are saved or
                sent.
              </small>
              <Button icon={CameraIcon} className={code ? "soft" : ""} onClick={() => scan(true)}>
                Scan with camera
              </Button>
            </div>
          )
        )}
        <Failure error={lookup.error} />
        {result && result.status !== "local" && (
          <>
            {result.status === "not_found" && !lookup.variables?.external && (
              <>
                <p>
                  No local match. You can send just this barcode to Open Food Facts to check their
                  public database.
                </p>
                <Button icon={Globe} onClick={() => check(true)}>
                  Check Open Food Facts
                </Button>
              </>
            )}
            {result.status === "not_found" && lookup.variables?.external && (
              <p role="status">No match in Open Food Facts.</p>
            )}
            {result.status === "unavailable" && (
              <>
                <p>Open Food Facts is unavailable.</p>
                <Button onClick={() => check(true)}>Retry Open Food Facts</Button>
              </>
            )}
            {result.status === "suggestion" && (
              <>
                <div>
                  <h3>{result.suggestion.name || "Unnamed product"}</h3>
                  {result.suggestion.brands && <small>{result.suggestion.brands} · </small>}
                  <a href={result.source_url} target="_blank" rel="noreferrer">
                    {result.source}
                  </a>
                </div>
                {hasLabel ? (
                  <>
                    <small>
                      Unverified values per{" "}
                      {basis === "100ml" || basis === "100g" ? `100 ${unit}` : "100 g or 100 ml"}.
                      Compare these with the package.
                    </small>
                    <LabelValues values={label} />
                  </>
                ) : (
                  <small>No usable nutrition values found. Check the package for details.</small>
                )}
                {user.admin && hasLabel && (
                  <label className="row">
                    <input
                      type="checkbox"
                      className="use-label"
                      checked={checked}
                      onChange={(e) => verify(e.target.checked)}
                    />
                    I verified the values per 100 {unit} on the package. Include them in the draft.
                  </label>
                )}
              </>
            )}
            {user.admin && (
              <Button
                className={
                  result.status === "unavailable" || !lookup.variables?.external ? "soft" : ""
                }
                onClick={draft}
              >
                Review food draft
              </Button>
            )}
          </>
        )}
        <Button icon={ArrowLeft} className="plain" onClick={close}>
          Back to search
        </Button>
      </div>
    </Dialog>
  )
}
