interface Window {
  __MATHCITY_CONFIG__?: Readonly<{
    BACKEND: 'supabase' | 'render'
    API_BASE_URL: string
    SUPABASE_URL?: string
    SUPABASE_ANON_KEY?: string
  }>
  __MATHCITY_STAGING_CONFIG__?: Readonly<{
    BACKEND: 'supabase'
    SUPABASE_URL: string
    SUPABASE_ANON_KEY: string
  }>
}

type CanvasLayer = {
  id: string
  type: string
  label: string
  text: string
  x: number
  y: number
  width: number
  height: number
  opacity: number
  padding: number
  fontSize: number
  borderRadius: number
  color: string
  bgColor: string
  align: string
  visible: boolean
  locked: boolean
  shadow: boolean
  route?: string
  src?: string
}

interface Window {
  _canvasLayers: CanvasLayer[]
  _canvasSelectedId: string | null
  _canvasUndoStack: string[]
  _canvasRedoStack: string[]
  _adminSupportHeartbeat?: number | null
  _lastWsNotifiedAt?: number
  _lastKnownSupportUnread?: number
  _annRangeStats?: Record<string, number>
  webkitAudioContext?: typeof AudioContext
  renderMathInElement?(root: HTMLElement, options: {
    delimiters: { left: string, right: string, display: boolean }[]
    throwOnError: boolean
  }): void
}
