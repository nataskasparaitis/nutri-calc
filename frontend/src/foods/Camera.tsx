import { useEffect, useRef, useState, useEffectEvent } from "react"
import { Button } from "../ui/controls"
import { barcodeError } from "./barcodeCheck"

type Detector = { detect: (source: HTMLVideoElement) => Promise<{ rawValue: string }[]> }
type Factory = {
  new (options: { formats: string[] }): Detector
  getSupportedFormats: () => Promise<string[]>
}
async function reader() {
  const native = (window as Window & { BarcodeDetector?: Factory }).BarcodeDetector
  if (native) {
    try {
      const supported = await native.getSupportedFormats()
      const formats = ["ean_8", "ean_13", "upc_a", "itf"].filter((f) => supported.includes(f))
      if (formats.includes("ean_13") && formats.includes("ean_8")) {
        const detector = new native({ formats })
        return async (video: HTMLVideoElement) =>
          (await detector.detect(video)).map((code) => code.rawValue)
      }
    } catch {
      /* Try the local decoder when the platform detector cannot start. */
    }
  }
  const { decoder } = await import("./decoder")
  return decoder()
}

export function Camera({ found, cancel }: { found: (code: string) => void; cancel: () => void }) {
  const ref = useRef<HTMLVideoElement>(null)
  const [error, setError] = useState("")
  const [attempt, retry] = useState(0)
  const [hint, advise] = useState(false)
  const success = useEffectEvent(found)
  const dismiss = useEffectEvent(cancel)
  useEffect(() => {
    let stopped = false,
      stream: MediaStream | undefined,
      timer: number | undefined
    const video = ref.current!
    function stop() {
      stopped = true
      window.clearTimeout(timer)
      stream?.getTracks().forEach((t) => t.stop())
      stream = undefined
      video.srcObject = null
    }
    function hide() {
      stop()
      dismiss()
    }
    function visibility() {
      if (document.hidden) hide()
    }
    async function start() {
      if (!window.isSecureContext || !navigator.mediaDevices?.getUserMedia) {
        setError("Camera access requires HTTPS and a supported browser. Enter the barcode above.")
        return
      }
      try {
        stream = await navigator.mediaDevices.getUserMedia({
          video: { facingMode: { ideal: "environment" } },
          audio: false,
        })
        if (stopped) {
          stop()
          return
        }
        video.srcObject = stream
        const [, detect] = await Promise.all([video.play(), reader()])
        let attempts = 0
        async function read() {
          if (stopped) return
          try {
            const codes = await detect(video)
            if (stopped) return
            const code = codes.find((v) => !barcodeError(v))
            if (code) {
              stop()
              success(code)
              return
            }
            if (++attempts === 12) advise(true)
            timer = window.setTimeout(() => void read(), 230)
          } catch {
            if (!stopped) {
              stop()
              setError("Couldn’t read this camera. Try again or enter the code above.")
            }
          }
        }
        await read()
      } catch (e) {
        if (stopped) return
        stop()
        setError(
          e instanceof DOMException && e.name === "NotAllowedError"
            ? "Camera permission was denied. Allow it in your browser or type the barcode."
            : "Couldn’t open the camera. Enter the code above or retry.",
        )
      }
    }
    document.addEventListener("visibilitychange", visibility)
    window.addEventListener("pagehide", hide)
    void start()
    return () => {
      stop()
      document.removeEventListener("visibilitychange", visibility)
      window.removeEventListener("pagehide", hide)
    }
  }, [attempt])
  return (
    <div className="stack">
      <video hidden={!!error} ref={ref} playsInline muted aria-label="Barcode viewfinder" />
      {error ? (
        <p role="alert">{error}</p>
      ) : (
        <small role="status">
          {hint
            ? "No readable barcode yet. Try more light or move back."
            : "Center the full barcode in the camera."}
        </small>
      )}
      <div className="row wrap">
        {(error || hint) && (
          <Button
            className="plain"
            onClick={() => {
              setError("")
              advise(false)
              retry(attempt + 1)
            }}
          >
            Retry camera
          </Button>
        )}
        <Button className="plain" onClick={cancel}>
          Cancel scan
        </Button>
      </div>
    </div>
  )
}
