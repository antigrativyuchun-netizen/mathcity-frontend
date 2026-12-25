import 'three'

// These optional classic scripts extend the global r128 namespace at runtime.
declare module 'three' {
  const OrbitControls: typeof import('three/examples/jsm/controls/OrbitControls').OrbitControls | undefined
  const GLTFLoader: typeof import('three/examples/jsm/loaders/GLTFLoader').GLTFLoader | undefined
}
