// Live 3D island: a procedural low-poly Mediterranean island with a solar park, battery yard,
// wind turbines, pylons and a harbour town. API: mount(element), cue({slide, camera, timeOfDay}),
// setMinute(minute), setUnits(n), setBlackout(phase), unmount(). Failures dispatch "twin:error" on the canvas.
import * as THREE from "three"

const W = 1600
const H = 900
const MAX_UNITS = 8

let s = null

// ---------- deterministic noise and terrain ----------

function hash(x, z) {
  const v = Math.sin(x * 127.1 + z * 311.7) * 43758.5453
  return v - Math.floor(v)
}

function vnoise(x, z) {
  const xi = Math.floor(x), zi = Math.floor(z), xf = x - xi, zf = z - zi
  const u = xf * xf * (3 - 2 * xf), v = zf * zf * (3 - 2 * zf)
  const a = hash(xi, zi), b = hash(xi + 1, zi), c = hash(xi, zi + 1), d = hash(xi + 1, zi + 1)
  return a + (b - a) * u + (c - a) * v + (a - b - c + d) * u * v
}

function fbm(x, z) {
  let sum = 0, amp = 0.5, f = 1
  for (let i = 0; i < 4; i++) { sum += amp * vnoise(x * f, z * f); f *= 2.03; amp *= 0.5 }
  return sum
}

const smooth = (a, b, x) => { const t = Math.min(1, Math.max(0, (x - a) / (b - a))); return t * t * (3 - 2 * t) }

const ZONES = {
  solar: { x: -30, z: 14, rx: 21, rz: 14, h: 1.6 },
  battery: { x: 0, z: 25, rx: 22, rz: 13, h: 1.6 },
  substation: { x: 7, z: 9, rx: 8, rz: 6.5, h: 1.7 },
  town: { x: 38, z: 6, rx: 22, rz: 17, h: 1.8 }
}

function landness(x, z) {
  const n = fbm(x * 0.05 + 10, z * 0.05 + 3)
  return 1 - (Math.hypot(x / 78, z / 46) + (n - 0.45) * 0.3)
}

function heightAt(x, z) {
  const land = landness(x, z)
  let h = land > 0 ? Math.min(land * 18, 1.3) + land * 3.5 : land * 16
  const ridge = 24 * Math.exp(-((z + 30) ** 2) / 240) * (0.5 + 0.7 * fbm(x * 0.06, z * 0.06)) +
    18 * Math.exp(-((x + 56) ** 2 + (z + 4) ** 2) / 320)
  h += ridge * smooth(0.02, 0.3, land)
  h += (fbm(x * 0.16, z * 0.16) - 0.45) * 1.8 * smooth(0, 0.2, land)
  for (const zone of Object.values(ZONES)) {
    const e = Math.hypot((x - zone.x) / zone.rx, (z - zone.z) / zone.rz)
    const w = 1 - smooth(1.0, 1.4, e)
    if (w > 0 && land > 0) h = h * (1 - w) + zone.h * w
  }
  return h
}

function rng(seed) {
  let a = seed >>> 0
  return () => { a = (a + 0x6D2B79F5) >>> 0; let t = a; t = Math.imul(t ^ (t >>> 15), t | 1); t ^= t + Math.imul(t ^ (t >>> 7), t | 61); return ((t ^ (t >>> 14)) >>> 0) / 4294967296 }
}

function inZone(x, z, pad = 1.15) {
  return Object.values(ZONES).some((zone) => Math.hypot((x - zone.x) / zone.rx, (z - zone.z) / zone.rz) < pad)
}

// ---------- builders ----------

const color = (r, g, b) => new THREE.Color(r, g, b)

function glowTexture() {
  const c = document.createElement("canvas")
  c.width = c.height = 64
  const g = c.getContext("2d")
  const grad = g.createRadialGradient(32, 32, 0, 32, 32, 32)
  grad.addColorStop(0, "rgba(255,255,255,1)")
  grad.addColorStop(0.25, "rgba(255,255,255,0.75)")
  grad.addColorStop(1, "rgba(255,255,255,0)")
  g.fillStyle = grad
  g.fillRect(0, 0, 64, 64)
  const tex = new THREE.CanvasTexture(c)
  tex.colorSpace = THREE.SRGBColorSpace
  return tex
}

function buildTerrain(scene) {
  const geo = new THREE.PlaneGeometry(230, 150, 115, 75).rotateX(-Math.PI / 2).toNonIndexed()
  const pos = geo.attributes.position
  for (let i = 0; i < pos.count; i++) pos.setY(i, heightAt(pos.getX(i), pos.getZ(i)))
  geo.computeVertexNormals()
  const colors = new Float32Array(pos.count * 3)
  const sand = color(0.86, 0.76, 0.55), wet = color(0.72, 0.8, 0.7), rock = color(0.8, 0.68, 0.52)
  const grass = color(0.4, 0.6, 0.16), dry = color(0.64, 0.62, 0.26), forest = color(0.22, 0.42, 0.14)
  const c = new THREE.Color(), a = new THREE.Vector3(), b = new THREE.Vector3(), d = new THREE.Vector3()
  for (let i = 0; i < pos.count; i += 3) {
    a.fromBufferAttribute(pos, i); b.fromBufferAttribute(pos, i + 1); d.fromBufferAttribute(pos, i + 2)
    const y = (a.y + b.y + d.y) / 3, cx = (a.x + b.x + d.x) / 3, cz = (a.z + b.z + d.z) / 3
    const ny = b.clone().sub(a).cross(d.clone().sub(a)).normalize().y
    const n = fbm(cx * 0.12, cz * 0.12)
    if (y < -0.4) c.copy(wet).lerp(color(0.2, 0.35, 0.45), smooth(-0.4, -6, y))
    else if (y < 1.15) c.copy(sand)
    else if (Math.abs(ny) < 0.6 || y > 25) c.copy(rock).multiplyScalar(0.92 + n * 0.16)
    else c.copy(grass).lerp(dry, smooth(0.35, 0.7, n)).lerp(forest, smooth(6, 16, y) * 0.8)
    const jitter = 0.94 + hash(cx, cz) * 0.1
    for (let k = 0; k < 3; k++) { colors[(i + k) * 3] = c.r * jitter; colors[(i + k) * 3 + 1] = c.g * jitter; colors[(i + k) * 3 + 2] = c.b * jitter }
  }
  geo.setAttribute("color", new THREE.BufferAttribute(colors, 3))
  const mesh = new THREE.Mesh(geo, new THREE.MeshStandardMaterial({ vertexColors: true, flatShading: true, roughness: 0.95 }))
  mesh.receiveShadow = true
  scene.add(mesh)

  const sea = new THREE.Mesh(new THREE.CircleGeometry(2600, 48).rotateX(-Math.PI / 2),
    new THREE.MeshStandardMaterial({ color: color(0.08, 0.42, 0.62), roughness: 0.25, metalness: 0.05, transparent: true, opacity: 0.84 }))
  sea.position.y = 0
  scene.add(sea)
  return { sea }
}

function pad(scene, zone, w, d, col) {
  const m = new THREE.Mesh(new THREE.BoxGeometry(w, 0.3, d), new THREE.MeshStandardMaterial({ color: col, roughness: 0.9 }))
  m.position.set(zone.x, zone.h + 0.3, zone.z)
  m.receiveShadow = true
  scene.add(m)
  return m
}

function fence(scene, x, z, w, d, y) {
  const pts = [[x - w / 2, z - d / 2], [x + w / 2, z - d / 2], [x + w / 2, z + d / 2], [x - w / 2, z + d / 2], [x - w / 2, z - d / 2]]
  const verts = []
  for (let i = 0; i < 4; i++) {
    const [x1, z1] = pts[i], [x2, z2] = pts[i + 1]
    verts.push(x1, y + 0.7, z1, x2, y + 0.7, z2)
  }
  const geo = new THREE.BufferGeometry()
  geo.setAttribute("position", new THREE.Float32BufferAttribute(verts, 3))
  scene.add(new THREE.LineSegments(geo, new THREE.LineBasicMaterial({ color: 0x6b6f72 })))
}

function buildSolar(scene) {
  const z = ZONES.solar
  pad(scene, z, 30, 19, 0xa09d90)
  fence(scene, z.x, z.z, 30.5, 19.5, z.h)
  const rows = 7, cols = 6
  const geo = new THREE.BoxGeometry(4.0, 0.12, 1.7)
  const mat = new THREE.MeshStandardMaterial({ color: color(0.1, 0.2, 0.55), roughness: 0.3, metalness: 0.45, emissive: color(0.02, 0.05, 0.14) })
  const mesh = new THREE.InstancedMesh(geo, mat, rows * cols)
  const m = new THREE.Matrix4(), q = new THREE.Quaternion().setFromEuler(new THREE.Euler(0.42, 0, 0))
  let i = 0
  for (let r = 0; r < rows; r++) for (let c = 0; c < cols; c++) {
    m.compose(new THREE.Vector3(z.x - 11.5 + c * 4.6, z.h + 1.15, z.z - 7 + r * 2.35), q, new THREE.Vector3(1, 1, 1))
    mesh.setMatrixAt(i++, m)
  }
  mesh.castShadow = true
  mesh.receiveShadow = true
  scene.add(mesh)
  const hut = new THREE.Mesh(new THREE.BoxGeometry(3, 2, 2.4), new THREE.MeshStandardMaterial({ color: 0xe8dcc4 }))
  hut.position.set(z.x + 13, z.h + 1, z.z + 7)
  hut.castShadow = true
  scene.add(hut)
}

function buildBattery(scene) {
  const z = ZONES.battery
  pad(scene, z, 34, 18, 0xa3a39c)
  fence(scene, z.x, z.z, 34.5, 18.5, z.h)
  const body = new THREE.InstancedMesh(new THREE.BoxGeometry(7.2, 3.8, 3.6), new THREE.MeshStandardMaterial({ color: 0xeceae2, roughness: 0.6 }), MAX_UNITS)
  const strip = new THREE.InstancedMesh(new THREE.BoxGeometry(5.4, 1.4, 0.08).translate(2.7, 0, 0), new THREE.MeshBasicMaterial({ color: color(0.35, 1.0, 0.4) }), MAX_UNITS)
  const frame = new THREE.InstancedMesh(new THREE.BoxGeometry(5.8, 1.8, 0.06), new THREE.MeshBasicMaterial({ color: 0x1c2a33 }), MAX_UNITS)
  body.castShadow = true
  const slots = []
  for (let r = 0; r < 2; r++) for (let c = 0; c < 4; c++) slots.push(new THREE.Vector3(z.x - 12 + c * 8, z.h + 0.4, z.z - 3.5 + r * 7))
  body.count = 0
  strip.count = 0
  frame.count = 0
  scene.add(body, strip, frame)
  return { body, strip, frame, slots, scales: new Array(MAX_UNITS).fill(0) }
}

function buildSubstation(scene) {
  const z = ZONES.substation
  pad(scene, z, 11, 9, 0x9c9c95)
  fence(scene, z.x, z.z, 11.5, 9.5, z.h)
  const mat = new THREE.MeshStandardMaterial({ color: 0x8d9296, roughness: 0.5, metalness: 0.4 })
  const house = new THREE.Mesh(new THREE.BoxGeometry(4, 2.4, 3), new THREE.MeshStandardMaterial({ color: 0xe6dcc8 }))
  house.position.set(z.x - 2.5, z.h + 1.2, z.z + 1.5)
  house.castShadow = true
  scene.add(house)
  for (let i = 0; i < 6; i++) {
    const t = new THREE.Mesh(new THREE.CylinderGeometry(0.25, 0.35, 3.2, 6), mat)
    t.position.set(z.x + 1 + (i % 3) * 1.6, z.h + 1.6, z.z - 2 + Math.floor(i / 3) * 2)
    t.castShadow = true
    scene.add(t)
  }
  const frame = new THREE.Mesh(new THREE.BoxGeometry(5.5, 0.2, 0.2), mat)
  frame.position.set(z.x + 2.6, z.h + 3.4, z.z - 1)
  scene.add(frame)
}

function buildTurbines(scene) {
  const turbines = []
  const white = new THREE.MeshStandardMaterial({ color: 0xf2f0ea, roughness: 0.5 })
  const red = new THREE.MeshStandardMaterial({ color: 0xc8402e })
  for (const x of [-62, -49, -36, -23]) {
    let best = -30, bestH = -1
    for (let z = -40; z <= -16; z += 1) { const h = heightAt(x, z); if (h > bestH) { bestH = h; best = z } }
    const z = best + 2, y = heightAt(x, z) - 0.3
    const g = new THREE.Group()
    g.position.set(x, y, z)
    const tower = new THREE.Mesh(new THREE.CylinderGeometry(0.28, 0.5, 15, 8), white)
    tower.position.y = 7.5
    const band = new THREE.Mesh(new THREE.CylinderGeometry(0.33, 0.33, 0.8, 8), red)
    band.position.y = 11
    const nacelle = new THREE.Mesh(new THREE.BoxGeometry(0.8, 0.8, 2.0), white)
    nacelle.position.set(0, 15, -0.2)
    const rotor = new THREE.Group()
    rotor.position.set(0, 15, 0.95)
    const hub = new THREE.Mesh(new THREE.SphereGeometry(0.45, 8, 6), white)
    rotor.add(hub)
    for (let b = 0; b < 3; b++) {
      const blade = new THREE.Mesh(new THREE.BoxGeometry(0.5, 7.5, 0.12).translate(0, 3.9, 0), white)
      blade.rotation.z = (b * Math.PI * 2) / 3
      blade.castShadow = true
      rotor.add(blade)
    }
    for (const part of [tower, nacelle]) part.castShadow = true
    g.add(tower, band, nacelle, rotor)
    g.rotation.y = 0.35
    rotor.rotation.z = hash(x, 1) * 6
    scene.add(g)
    turbines.push(rotor)
  }
  return turbines
}

function buildPylons(scene, path) {
  const mat = new THREE.LineBasicMaterial({ color: 0x3f474d })
  const arm = new THREE.MeshStandardMaterial({ color: 0x4a5258, metalness: 0.5, roughness: 0.5 })
  const tops = []
  for (const [x, z] of path) {
    const y = heightAt(x, z)
    const tower = new THREE.LineSegments(new THREE.EdgesGeometry(new THREE.CylinderGeometry(0.35, 1.3, 10, 4, 5)), mat)
    tower.position.set(x, y + 5, z)
    tower.rotation.y = Math.PI / 4
    const bar = new THREE.Mesh(new THREE.BoxGeometry(4, 0.18, 0.18), arm)
    bar.position.set(x, y + 9, z)
    bar.lookAt(x + 1, y + 9, z + 1)
    bar.rotation.set(0, Math.atan2(1, 1), 0)
    scene.add(tower, bar)
    tops.push(new THREE.Vector3(x, y + 9, z))
  }
  return tops
}

function catenary(points, sag = 1.2, steps = 12) {
  const out = []
  for (let i = 0; i < points.length - 1; i++) {
    const a = points[i], b = points[i + 1]
    for (let k = 0; k < steps; k++) {
      const t = k / steps
      const p = a.clone().lerp(b, t)
      p.y -= sag * 4 * t * (1 - t)
      out.push(p)
    }
  }
  out.push(points[points.length - 1].clone())
  return out
}

function ground(points, lift = 0.35) {
  const out = []
  for (let i = 0; i < points.length - 1; i++) {
    const [x1, z1] = points[i], [x2, z2] = points[i + 1]
    const n = Math.max(2, Math.ceil(Math.hypot(x2 - x1, z2 - z1) / 1.2))
    for (let k = 0; k < n; k++) { const x = x1 + (x2 - x1) * (k / n), z = z1 + (z2 - z1) * (k / n); out.push(new THREE.Vector3(x, heightAt(x, z) + lift, z)) }
  }
  const [x, z] = points[points.length - 1]
  out.push(new THREE.Vector3(x, heightAt(x, z) + lift, z))
  return out
}

function wire(scene, pts, col = 0x2c3338) {
  scene.add(new THREE.Line(new THREE.BufferGeometry().setFromPoints(pts), new THREE.LineBasicMaterial({ color: col })))
}

function track(scene, pts) {
  const curve = new THREE.CatmullRomCurve3(pts)
  const tube = new THREE.Mesh(new THREE.TubeGeometry(curve, pts.length * 2, 0.18, 5), new THREE.MeshStandardMaterial({ color: 0x8a7a5c, roughness: 0.9 }))
  scene.add(tube)
}

function makeFlow(scene, pts, count, size, tex) {
  const lengths = [0]
  for (let i = 1; i < pts.length; i++) lengths.push(lengths[i - 1] + pts[i].distanceTo(pts[i - 1]))
  const total = lengths[lengths.length - 1]
  const geo = new THREE.BufferGeometry()
  const pos = new Float32Array(count * 3)
  geo.setAttribute("position", new THREE.BufferAttribute(pos, 3))
  const mat = new THREE.PointsMaterial({ size, map: tex, transparent: true, depthWrite: false, blending: THREE.AdditiveBlending, color: 0xffb640, opacity: 0, sizeAttenuation: true })
  const points = new THREE.Points(geo, mat)
  points.frustumCulled = false
  scene.add(points)
  const at = (u, out) => {
    const d = u * total
    let i = 1
    while (i < lengths.length - 1 && lengths[i] < d) i++
    const t = (d - lengths[i - 1]) / Math.max(1e-6, lengths[i] - lengths[i - 1])
    return out.copy(pts[i - 1]).lerp(pts[i], t)
  }
  return { points, mat, geo, count, at, phase: 0, total, level: 0, target: 0, dir: 1, speed: 6, col: new THREE.Color(0xffb640) }
}

function buildTown(scene, tex) {
  const z = ZONES.town
  const random = rng(7)
  const pave = new THREE.Mesh(new THREE.CylinderGeometry(1, 1, 0.2, 40).scale(z.rx * 0.98, 1, z.rz * 0.95), new THREE.MeshStandardMaterial({ color: 0xc9bea8, roughness: 0.95 }))
  pave.position.set(z.x, z.h + 0.02, z.z)
  pave.receiveShadow = true
  scene.add(pave)

  const houses = []
  for (let gx = -5; gx <= 5; gx++) for (let gz = -4; gz <= 4; gz++) {
    if (gz === 0 || gx === -1) continue // main street and cross street
    const x = z.x + gx * 3.9 + (random() - 0.5) * 0.6
    const zz = z.z + gz * 3.6 + (random() - 0.5) * 0.6
    if (Math.hypot((x - z.x) / (z.rx * 0.92), (zz - z.z) / (z.rz * 0.9)) > 1) continue
    const w = 2.2 + random() * 1.1, d = 2.2 + random() * 0.9
    const floors = 1 + Math.floor(random() * 3)
    houses.push({ x, z: zz, w, d, h: floors * 1.25 + 0.3, floors, roof: random() < 0.6, tint: Math.floor(random() * 4) })
  }
  const tints = [0xf1e8d6, 0xf6f2e8, 0xe9cfa4, 0xf0d2bd].map((c) => new THREE.Color(c))
  const walls = new THREE.InstancedMesh(new THREE.BoxGeometry(1, 1, 1).translate(0, 0.5, 0), new THREE.MeshStandardMaterial({ roughness: 0.85, flatShading: true }), houses.length + 1)
  const roofs = new THREE.InstancedMesh(new THREE.ConeGeometry(0.75, 0.6, 4).rotateY(Math.PI / 4).translate(0, 0.3, 0), new THREE.MeshStandardMaterial({ color: 0xc4553a, flatShading: true }), houses.length)
  const m = new THREE.Matrix4(), q = new THREE.Quaternion()
  const windowSpots = []
  let roofCount = 0
  houses.forEach((h, i) => {
    const y = z.h + 0.1
    m.compose(new THREE.Vector3(h.x, y, h.z), q, new THREE.Vector3(h.w, h.h, h.d))
    walls.setMatrixAt(i, m)
    walls.setColorAt(i, tints[h.tint])
    if (h.roof) { m.compose(new THREE.Vector3(h.x, y + h.h, h.z), q, new THREE.Vector3(h.w * 1.02, 1.1, h.d * 1.02)); roofs.setMatrixAt(roofCount++, m) }
    for (let f = 0; f < h.floors; f++) {
      const wy = y + 0.75 + f * 1.25
      const nx = Math.max(1, Math.floor(h.w / 0.95))
      for (let k = 0; k < nx; k++) windowSpots.push({ p: new THREE.Vector3(h.x - h.w / 2 + (k + 0.5) * (h.w / nx), wy, h.z + h.d / 2 + 0.02), ry: 0 })
      const nz = Math.max(1, Math.floor(h.d / 0.95))
      for (let k = 0; k < nz; k++) windowSpots.push({ p: new THREE.Vector3(h.x + h.w / 2 + 0.02, wy, h.z - h.d / 2 + (k + 0.5) * (h.d / nz)), ry: Math.PI / 2 })
      for (let k = 0; k < nz; k++) windowSpots.push({ p: new THREE.Vector3(h.x - h.w / 2 - 0.02, wy, h.z - h.d / 2 + (k + 0.5) * (h.d / nz)), ry: -Math.PI / 2 })
    }
  })
  // The apartment block of slide 1, with its empty roof.
  const apt = { x: z.x - 12, z: z.z + 8.5, w: 6, d: 4.4, h: 8.2, floors: 6 }
  m.compose(new THREE.Vector3(apt.x, z.h + 0.1, apt.z), q, new THREE.Vector3(apt.w, apt.h, apt.d))
  walls.setMatrixAt(houses.length, m)
  walls.setColorAt(houses.length, new THREE.Color(0xe7e2d8))
  for (let f = 0; f < apt.floors; f++) {
    const wy = z.h + 0.9 + f * 1.3
    for (let k = 0; k < 6; k++) windowSpots.push({ p: new THREE.Vector3(apt.x - apt.w / 2 + (k + 0.5), wy, apt.z + apt.d / 2 + 0.02), ry: 0 })
    for (let k = 0; k < 4; k++) windowSpots.push({ p: new THREE.Vector3(apt.x + apt.w / 2 + 0.02, wy, apt.z - apt.d / 2 + (k + 0.5) * 1.1), ry: Math.PI / 2 })
  }
  roofs.count = roofCount
  walls.castShadow = walls.receiveShadow = roofs.castShadow = true
  scene.add(walls, roofs)

  const roofMark = new THREE.Mesh(new THREE.PlaneGeometry(apt.w - 0.6, apt.d - 0.6).rotateX(-Math.PI / 2), new THREE.MeshBasicMaterial({ color: 0xffc21a, transparent: true, opacity: 0, depthWrite: false }))
  roofMark.position.set(apt.x, z.h + 0.1 + apt.h + 0.03, apt.z)
  scene.add(roofMark)

  // Church with a dome and a bell tower.
  const cream = new THREE.MeshStandardMaterial({ color: 0xf0e4cc, flatShading: true })
  const church = new THREE.Mesh(new THREE.BoxGeometry(4, 3, 6), cream)
  church.position.set(z.x + 9, z.h + 1.6, z.z - 9)
  const dome = new THREE.Mesh(new THREE.SphereGeometry(1.7, 10, 6, 0, Math.PI * 2, 0, Math.PI / 2), new THREE.MeshStandardMaterial({ color: 0xc4553a, flatShading: true }))
  dome.position.set(z.x + 9, z.h + 3.1, z.z - 9)
  const bell = new THREE.Mesh(new THREE.BoxGeometry(1.5, 7, 1.5), cream)
  bell.position.set(z.x + 9, z.h + 3.6, z.z - 13)
  for (const part of [church, dome, bell]) { part.castShadow = true; scene.add(part) }

  // Windows: three in four light up at night.
  const lit = windowSpots.filter((_, i) => hash(i, 3) < 0.75)
  const dark = windowSpots.filter((_, i) => hash(i, 3) >= 0.75)
  const winGeo = new THREE.PlaneGeometry(0.42, 0.55)
  const litMat = new THREE.MeshStandardMaterial({ color: 0x3b4a58, emissive: 0xffc366, emissiveIntensity: 0, roughness: 0.3 })
  const darkMat = new THREE.MeshStandardMaterial({ color: 0x3b4a58, roughness: 0.3 })
  const place = (list, mat) => {
    const mesh = new THREE.InstancedMesh(winGeo, mat, list.length)
    list.forEach((w, i) => { m.compose(w.p, new THREE.Quaternion().setFromEuler(new THREE.Euler(0, w.ry, 0)), new THREE.Vector3(1, 1, 1)); mesh.setMatrixAt(i, m) })
    scene.add(mesh)
    return mesh
  }
  place(lit, litMat)
  place(dark, darkMat)

  // Street lights along the two streets and the harbour road.
  const lamps = []
  for (let gx = -5; gx <= 5; gx++) lamps.push([z.x + gx * 3.9 + 1.9, z.z + 1.7])
  for (let gz = -4; gz <= 4; gz++) lamps.push([z.x - 3.9 + 1.9, z.z + gz * 3.6 + 1.8])
  const lampPos = []
  const poleGeo = new THREE.CylinderGeometry(0.06, 0.06, 1.8, 4).translate(0, 0.9, 0)
  const poles = new THREE.InstancedMesh(poleGeo, new THREE.MeshStandardMaterial({ color: 0x3a3f44 }), lamps.length)
  lamps.forEach(([x, zz], i) => {
    m.compose(new THREE.Vector3(x, z.h + 0.1, zz), q, new THREE.Vector3(1, 1, 1)); poles.setMatrixAt(i, m)
    lampPos.push(x, z.h + 2.0, zz)
  })
  scene.add(poles)
  const glowGeo = new THREE.BufferGeometry()
  const windowGlow = lit.filter((_, i) => i % 2 === 0)
  for (const w of windowGlow) lampPos.push(w.p.x, w.p.y, w.p.z + (w.ry === 0 ? 0.15 : 0))
  glowGeo.setAttribute("position", new THREE.Float32BufferAttribute(lampPos, 3))
  const glowMat = new THREE.PointsMaterial({ size: 1.6, map: tex, color: 0xffb84d, transparent: true, opacity: 0, depthWrite: false, blending: THREE.AdditiveBlending })
  scene.add(new THREE.Points(glowGeo, glowMat))

  return { litMat, glowMat, roofMark, apt }
}

function buildHarbour(scene) {
  const x = 50
  let zs = 10
  while (zs < 60 && heightAt(x, zs) > 0.2) zs += 0.5
  const conc = new THREE.MeshStandardMaterial({ color: 0xd9d3c4 })
  const pier = new THREE.Mesh(new THREE.BoxGeometry(3, 0.8, 16), conc)
  pier.position.set(x, 0.3, zs + 7)
  const head = new THREE.Mesh(new THREE.BoxGeometry(12, 0.8, 2.6), conc)
  head.position.set(x + 3, 0.3, zs + 14)
  pier.receiveShadow = head.receiveShadow = true
  scene.add(pier, head)
  const hull = new THREE.MeshStandardMaterial({ color: 0xf4f1ea, flatShading: true })
  const trim = new THREE.MeshStandardMaterial({ color: 0x2f6fa0 })
  for (const [bx, bz, r] of [[x - 3.2, zs + 5, 0.1], [x + 3.4, zs + 9, -0.15], [x + 7, zs + 17.5, 1.5]]) {
    const b = new THREE.Group()
    const h = new THREE.Mesh(new THREE.BoxGeometry(1.5, 0.6, 4).translate(0, 0.3, 0), hull)
    const c = new THREE.Mesh(new THREE.BoxGeometry(1.0, 0.6, 1.4).translate(0, 0.9, -0.4), trim)
    b.add(h, c)
    b.position.set(bx, 0, bz)
    b.rotation.y = r
    b.castShadow = true
    scene.add(b)
  }
  const lights = []
  for (let k = 0; k < 4; k++) lights.push(x, 1.6, zs + 1 + k * 4.5)
  return lights
}

function scatter(scene) {
  const random = rng(42)
  const cyp = [], round = [], rocks = []
  for (let tries = 0; tries < 9000 && cyp.length + round.length < 700; tries++) {
    const x = (random() - 0.5) * 190, z = (random() - 0.5) * 120
    const h = heightAt(x, z)
    if (h < 1.4 || h > 24 || inZone(x, z, 1.2)) continue
    if (Math.abs(x - 0) < 4 && z > -5) continue
    const forest = smooth(3, 10, h)
    if (random() > 0.35 + forest * 0.6) continue
    ;(random() < 0.55 ? cyp : round).push([x, h, z, 0.7 + random() * 0.7])
  }
  for (let tries = 0; tries < 3000 && rocks.length < 90; tries++) {
    const x = (random() - 0.5) * 200, z = (random() - 0.5) * 130
    const h = heightAt(x, z)
    if (h < -0.6 || h > 2.2 || inZone(x, z, 1.1)) continue
    rocks.push([x, h, z, 1 + random() * 2.2])
  }
  const m = new THREE.Matrix4(), q = new THREE.Quaternion()
  const add = (geo, mat, list, sy = 1) => {
    const mesh = new THREE.InstancedMesh(geo, mat, list.length)
    list.forEach(([x, y, z, sc], i) => {
      q.setFromEuler(new THREE.Euler(0, hash(x, z) * 6, 0))
      m.compose(new THREE.Vector3(x, y - 0.1, z), q, new THREE.Vector3(sc, sc * sy, sc)); mesh.setMatrixAt(i, m)
    })
    mesh.castShadow = true
    mesh.receiveShadow = true
    scene.add(mesh)
  }
  add(new THREE.ConeGeometry(0.55, 3.4, 6).translate(0, 1.7, 0), new THREE.MeshStandardMaterial({ color: 0x2f5a2a, flatShading: true }), cyp)
  add(new THREE.IcosahedronGeometry(1.1, 0).translate(0, 1.2, 0), new THREE.MeshStandardMaterial({ color: 0x4f7a2c, flatShading: true }), round)
  add(new THREE.DodecahedronGeometry(1, 0), new THREE.MeshStandardMaterial({ color: 0xd2bc98, flatShading: true }), rocks, 0.6)
}

function buildSky(scene) {
  const uniforms = { top: { value: new THREE.Color() }, bottom: { value: new THREE.Color() } }
  const sky = new THREE.Mesh(new THREE.SphereGeometry(3200, 32, 16), new THREE.ShaderMaterial({
    uniforms, side: THREE.BackSide, depthWrite: false, fog: false,
    vertexShader: "varying vec3 vP; void main(){ vP = (modelMatrix * vec4(position,1.0)).xyz; gl_Position = projectionMatrix * modelViewMatrix * vec4(position,1.0); }",
    fragmentShader: "uniform vec3 top; uniform vec3 bottom; varying vec3 vP; void main(){ float h = normalize(vP - cameraPosition).y; float t = smoothstep(-0.05, 0.45, h); gl_FragColor = vec4(mix(bottom, top, t), 1.0); }"
  }))
  sky.renderOrder = -1
  scene.add(sky)
  const random = rng(99)
  const stars = []
  for (let i = 0; i < 500; i++) {
    const a = random() * Math.PI * 2, e = 0.12 + random() * 1.3
    stars.push(Math.cos(a) * Math.cos(e) * 3000, Math.sin(e) * 3000, Math.sin(a) * Math.cos(e) * 3000)
  }
  const geo = new THREE.BufferGeometry()
  geo.setAttribute("position", new THREE.Float32BufferAttribute(stars, 3))
  const starMat = new THREE.PointsMaterial({ size: 2, sizeAttenuation: false, color: 0xffffff, transparent: true, opacity: 0, fog: false, depthWrite: false })
  scene.add(new THREE.Points(geo, starMat))
  return { uniforms, starMat, sky }
}

// ---------- camera ----------

const SHOTS = {
  wide: { pos: [-28, 64, 104], at: [4, 0, 4] },
  island: { pos: [-16, 112, 150], at: [2, 0, 4] },
  apartment: { pos: [-10, 24, 62], at: [12, 4, 8] },
  solar: { pos: [-62, 40, 62], at: [-22, 0, 14] },
  site: { pos: [-36, 20, 52], at: [-14, 1, 19] },
  street: { pos: [12, 13, 44], at: [38, 3, 2] },
  grid: { pos: [-14, 30, 52], at: [20, 3, 0] },
  battery: { pos: [-5, 16, 46], at: [-5, 2, 24], orbit: 0.12 },
  pan: { pos: [-40, 60, 96], at: [0, 0, 4], pan: 0.6 }
}

const SLIDE_SHOTS = { key: "apartment", waste: "solar", fund: "site", night: "street", ledger: "battery", city: "street", grid: "grid", biz: "pan", road: "island", close: "island" }

// ---------- public API ----------

export function mount(element) {
  if (s) unmount()
  const canvas = element.tagName === "CANVAS" ? element : element.appendChild(document.createElement("canvas"))
  const renderer = new THREE.WebGLRenderer({ canvas, antialias: true, powerPreference: "high-performance" })
  renderer.setPixelRatio(Math.min(window.devicePixelRatio || 1, 2))
  renderer.setSize(canvas.clientWidth || W, canvas.clientHeight || H, false)
  renderer.toneMapping = THREE.ACESFilmicToneMapping
  renderer.toneMappingExposure = 1.05
  renderer.shadowMap.enabled = true
  renderer.shadowMap.type = THREE.PCFSoftShadowMap

  const scene = new THREE.Scene()
  scene.fog = new THREE.Fog(0xbfd8e6, 170, 520)
  const camera = new THREE.PerspectiveCamera(38, (canvas.clientWidth || W) / (canvas.clientHeight || H), 0.5, 7000)

  const hemi = new THREE.HemisphereLight(0xcfe3ff, 0x7a6a4a, 1.0)
  const sun = new THREE.DirectionalLight(0xffffff, 2.6)
  sun.castShadow = true
  sun.shadow.mapSize.set(2048, 2048)
  Object.assign(sun.shadow.camera, { left: -110, right: 110, top: 80, bottom: -80, near: 10, far: 400 })
  sun.shadow.bias = -0.0005
  sun.shadow.normalBias = 0.05
  const moon = new THREE.DirectionalLight(0x8fa8ff, 0)
  moon.position.set(-60, 120, 40)
  scene.add(hemi, sun, sun.target, moon)

  const tex = glowTexture()
  const sky = buildSky(scene)
  const { sea } = buildTerrain(scene)
  buildSolar(scene)
  const battery = buildBattery(scene)
  buildSubstation(scene)
  const turbines = buildTurbines(scene)
  const town = buildTown(scene, tex)
  const harbourLamps = buildHarbour(scene)
  scatter(scene)

  const hg = new THREE.BufferGeometry()
  hg.setAttribute("position", new THREE.Float32BufferAttribute(harbourLamps, 3))
  scene.add(new THREE.Points(hg, town.glowMat))

  // Lines: solar -> battery (ground), battery -> substation (ground), substation -> pylons -> town (overhead).
  const chargePts = ground([[-15, 15], [-12, 19], [-10, 23], [-13.6, 23]])
  const storePts = ground([[3.6, 22], [6, 18], [7, 14]])
  const tops = buildPylons(scene, [[10, 6], [13, -1], [17, -6], [22, -9]])
  const overhead = catenary([new THREE.Vector3(7, ZONES.substation.h + 3.4, 8), ...tops, new THREE.Vector3(28, ZONES.town.h + 3, -6)])
  for (const off of [-1.6, 1.6]) wire(scene, overhead.map((p) => p.clone().add(new THREE.Vector3(off * 0.7, 0, off * 0.7))))
  wire(scene, overhead)
  track(scene, chargePts)
  track(scene, storePts)
  const flows = {
    charge: makeFlow(scene, chargePts, 22, 1.6, tex),
    grid: makeFlow(scene, [...storePts, ...overhead], 60, 1.5, tex)
  }

  const shot = SHOTS.wide
  camera.position.fromArray(shot.pos)
  const look = new THREE.Vector3().fromArray(shot.at)
  camera.lookAt(look)

  s = {
    renderer, scene, camera, canvas, hemi, sun, moon, sky, sea, battery, turbines, town, flows,
    shot: "wide", camPos: camera.position.clone(), camAt: look, slide: null,
    minute: 720, targetMinute: 720, units: 0, soc: 0, socShown: 0, flow: "idle", phase: "none", lights: 0, time: 0,
    raf: 0, last: performance.now(), frames: 0, fpsAt: performance.now(), fps: 0
  }
  s.onVisibility = () => { if (document.hidden) stop(); else start() }
  document.addEventListener("visibilitychange", s.onVisibility)
  apply(0)
  renderer.render(scene, camera)
  start()
}

export function cue({ slide, camera } = {}) {
  if (!s) return
  s.slide = slide ?? null
  s.shot = SLIDE_SHOTS[slide] ?? (typeof camera === "string" && SHOTS[camera] ? camera : "wide")
}

export function setMinute(minute) {
  if (!s || !Number.isFinite(minute)) return
  s.targetMinute = ((minute % 1440) + 1440) % 1440
}

export function setUnits(n) {
  if (!s || !Number.isFinite(n)) return
  s.units = Math.max(0, Math.min(MAX_UNITS, Math.floor(n)))
}

export function setBattery({ soc, flow } = {}) {
  if (!s) return
  if (Number.isFinite(soc)) s.soc = Math.max(0, Math.min(100, soc))
  s.flow = ["charge", "discharge"].includes(flow) ? flow : "idle"
}

export function setBlackout(phase) {
  if (!s) return
  s.phase = phase || "none"
}

export function fps() { return s ? s.fps : 0 }

export function unmount() {
  if (!s) return
  stop()
  document.removeEventListener("visibilitychange", s.onVisibility)
  s.scene.traverse((o) => { o.geometry?.dispose(); const m = o.material; if (m) (Array.isArray(m) ? m : [m]).forEach((x) => { x.map?.dispose(); x.dispose() }) })
  s.renderer.dispose()
  s = null
}

// ---------- loop ----------

function start() {
  if (!s || s.raf) return
  s.last = performance.now()
  s.raf = requestAnimationFrame(frame)
}

function stop() {
  if (!s || !s.raf) return
  cancelAnimationFrame(s.raf)
  s.raf = 0
}

function frame(now) {
  if (!s) return
  s.raf = requestAnimationFrame(frame)
  const dt = Math.min(0.1, (now - s.last) / 1000)
  s.last = now
  try {
    apply(dt)
    s.renderer.render(s.scene, s.camera)
  } catch (error) {
    const canvas = s.canvas
    stop()
    canvas.dispatchEvent(new CustomEvent("twin:error", { detail: { error } }))
    return
  }
  s.frames++
  if (now - s.fpsAt >= 1000) { s.fps = Math.round((s.frames * 1000) / (now - s.fpsAt)); s.frames = 0; s.fpsAt = now; s.canvas.dataset.fps = s.fps }
}

const tmp = new THREE.Vector3()
const DAY_TOP = color(0.22, 0.48, 0.85), DAY_BOTTOM = color(0.78, 0.88, 0.96)
const GOLD_TOP = color(0.3, 0.34, 0.62), GOLD_BOTTOM = color(1.0, 0.62, 0.38)
const NIGHT_TOP = color(0.015, 0.03, 0.09), NIGHT_BOTTOM = color(0.07, 0.11, 0.24)
const WARM = color(1.0, 0.95, 0.86), ORANGE = color(1.0, 0.58, 0.3)
const AMBER = color(1.0, 0.68, 0.22), CYAN = color(0.3, 1.0, 0.7)

function apply(dt) {
  s.time += dt
  // Minute: ease along the shorter way round the clock.
  const diff = ((s.targetMinute - s.minute + 720 + 1440) % 1440) - 720
  s.minute = (s.minute + diff * Math.min(1, dt * 2.5) + 1440) % 1440
  if (dt === 0) s.minute = s.targetMinute
  const hour = s.minute / 60

  const arc = (hour - 6) / 13
  const elev = Math.sin(Math.PI * arc)
  const day = smooth(-0.04, 0.22, elev)
  const golden = (1 - smooth(0.05, 0.62, elev)) * smooth(-0.12, 0.05, elev)
  const night = 1 - day

  const az = Math.PI * Math.min(1, Math.max(0, arc))
  s.sun.position.set(Math.cos(az) * 140, Math.max(8, elev * 160), 90)
  s.sun.target.position.set(0, 0, 0)
  s.sun.color.copy(WARM).lerp(ORANGE, golden)
  s.sun.intensity = 2.7 * day
  s.moon.intensity = 0.9 * night
  s.hemi.color.setRGB(0.8, 0.88, 1.0).lerp(color(0.32, 0.4, 0.75), night)
  s.hemi.groundColor.setRGB(0.5, 0.43, 0.3).lerp(color(0.07, 0.08, 0.16), night)
  s.hemi.intensity = 1.1 - night * 0.3

  const top = DAY_TOP.clone().lerp(GOLD_TOP, golden).lerp(NIGHT_TOP, night)
  const bottom = DAY_BOTTOM.clone().lerp(GOLD_BOTTOM, golden).lerp(NIGHT_BOTTOM, night)
  s.sky.uniforms.top.value.copy(top)
  s.sky.uniforms.bottom.value.copy(bottom)
  s.scene.fog.color.copy(bottom)
  s.sky.starMat.opacity = smooth(0.5, 1, night) * 0.9
  s.sea.material.color.setRGB(0.08, 0.42, 0.62).lerp(color(0.03, 0.09, 0.2), night * 0.85)

  // Town lights follow darkness; a fault puts them out, restore brings them back from the battery.
  const want = s.phase === "fault" ? 0 : smooth(0.35, 0.8, night)
  s.lights += (want - s.lights) * Math.min(1, dt * (s.phase === "fault" ? 8 : 2.5))
  if (dt === 0) s.lights = want
  s.town.litMat.emissiveIntensity = s.lights * 1.3
  s.town.glowMat.opacity = s.lights * 0.9

  // Slide 1: the empty roof pulses.
  s.town.roofMark.material.opacity = s.slide === "key" ? 0.6 + 0.3 * Math.sin(s.time * 3) : 0

  // Battery containers: one per live unit, growing in when it appears.
  const b = s.battery
  const mtx = new THREE.Matrix4(), q = new THREE.Quaternion()
  let shown = 0
  for (let i = 0; i < MAX_UNITS; i++) {
    const target = i < s.units ? 1 : 0
    b.scales[i] += (target - b.scales[i]) * Math.min(1, dt * 3)
    if (dt === 0) b.scales[i] = target
    if (b.scales[i] < 0.01) continue
    const k = b.scales[i], p = b.slots[i]
    mtx.compose(tmp.set(p.x, p.y + 1.9 * k, p.z), q, new THREE.Vector3(k, k, k))
    b.body.setMatrixAt(shown, mtx)
    mtx.compose(tmp.set(p.x, p.y + 2.1 * k, p.z + 1.82 * k), q, new THREE.Vector3(k, k, k))
    b.frame.setMatrixAt(shown, mtx)
    const fill = Math.max(0.04, s.socShown / 100) * (s.flow === "idle" ? 1 : 0.92 + 0.08 * Math.sin(s.time * 4 + i))
    mtx.compose(tmp.set(p.x - 2.7 * k, p.y + 2.1 * k, p.z + 1.86 * k), q, new THREE.Vector3(k * fill, k, k))
    b.strip.setMatrixAt(shown, mtx)
    shown++
  }
  b.body.count = b.strip.count = b.frame.count = shown
  b.body.instanceMatrix.needsUpdate = b.strip.instanceMatrix.needsUpdate = b.frame.instanceMatrix.needsUpdate = true
  s.socShown += (s.soc - s.socShown) * Math.min(1, dt * 2)
  if (dt === 0) s.socShown = s.soc
  const pulse = s.flow === "charge" ? 0.75 + 0.25 * Math.sin(s.time * 5) : 1
  b.strip.material.color.copy(s.soc < 20 ? color(1.0, 0.55, 0.2) : CYAN).multiplyScalar(pulse)

  for (const r of s.turbines) r.rotation.z -= dt * 1.4

  // Power flow follows the simulated battery: solar -> battery while charging, battery -> town while discharging.
  const fc = s.flows.charge, fg = s.flows.grid
  const charging = s.flow === "charge" && s.units > 0
  const delivering = s.flow === "discharge" && s.units > 0 && s.phase !== "fault"
  fc.target = charging ? 1 : 0
  fc.dir = 1
  fc.col.copy(AMBER)
  fg.target = delivering ? 1 : 0
  fg.dir = 1
  fg.col.copy(CYAN)
  fg.speed = s.phase === "restore" ? 14 : 7
  for (const f of [fc, fg]) {
    f.level += (f.target - f.level) * Math.min(1, dt * 3)
    f.mat.opacity = f.level
    f.mat.color.copy(f.col)
    f.points.visible = f.level > 0.01
    if (!f.points.visible) continue
    f.phase = (f.phase + (dt * f.speed * f.dir) / f.total + 1) % 1
    const arr = f.geo.attributes.position.array
    for (let i = 0; i < f.count; i++) {
      f.at((i / f.count + f.phase) % 1, tmp)
      arr[i * 3] = tmp.x; arr[i * 3 + 1] = tmp.y; arr[i * 3 + 2] = tmp.z
    }
    f.geo.attributes.position.needsUpdate = true
  }

  // Camera: ease towards the slide's shot; some shots orbit or pan slowly.
  const shot = SHOTS[s.shot] ?? SHOTS.wide
  const goalAt = tmp.fromArray(shot.at).clone()
  const goalPos = new THREE.Vector3().fromArray(shot.pos)
  if (shot.orbit) {
    const off = goalPos.clone().sub(goalAt)
    off.applyAxisAngle(new THREE.Vector3(0, 1, 0), Math.sin(s.time * shot.orbit) * 0.9)
    goalPos.copy(goalAt).add(off)
  } else if (shot.pan) {
    goalPos.x += Math.sin(s.time * 0.12) * 18 * shot.pan
    goalAt.x += Math.sin(s.time * 0.12) * 14 * shot.pan
  } else {
    goalPos.x += Math.sin(s.time * 0.1) * 1.5
    goalPos.y += Math.sin(s.time * 0.13) * 0.6
  }
  const k = dt === 0 ? 1 : 1 - Math.exp(-dt * 1.4)
  s.camPos.lerp(goalPos, k)
  s.camAt.lerp(goalAt, k)
  s.camera.position.copy(s.camPos)
  s.camera.lookAt(s.camAt)
}
