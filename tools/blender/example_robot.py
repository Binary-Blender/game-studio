import sys, math
sys.path.append(r"C:\dev\game-studio\tools\blender")
import cutout as C
C.reset()
blue, dark, brass, steel, amber = C.toon("#4a7fa0"), C.toon("#1a1e20"), C.toon("#c9a24f"), C.toon("#8c9290"), C.glow("#ffb347", 3)
body = C.box("body", (0.55, 0.42, 0.62), (0, 0, 0.78), blue, bevel=0.08)
C.box("stripe", (0.56, 0.43, 0.07), (0, 0, 0.6), brass, bevel=0.02)
C.box("slot", (0.05, 0.3, 0.05), (0.27, 0, 0.88), dark)
head = C.box("head", (0.42, 0.36, 0.3), (0, 0, 1.24), C.toon("#5b93b3"), bevel=0.12)
C.box("visor", (0.06, 0.3, 0.16), (0.2, 0, 1.25), dark, bevel=0.03)
C.sphere("eye", 0.06, (0.235, 0, 1.25), amber)
C.cyl("fork", 0.04, 0.4, (0, 0, 0.32), steel)
wheel = C.torus("wheel", 0.17, 0.06, (0, 0, 0.2), dark, rot=(math.pi/2, 0, 0))
hub = C.cyl("hub", 0.08, 0.1, (0, 0, 0.2), steel, rot=(math.pi/2, 0, 0))
C.cyl("antenna", 0.012, 0.3, (-0.1, 0, 1.52), steel)
C.box("flag", (0.12, 0.01, 0.07), (-0.04, 0, 1.63), C.toon("#b8432f"))
C.box("parcel", (0.28, 0.22, 0.22), (0.36, 0.05, 0.72), C.toon("#b78f58"), bevel=0.01)
def pose(i):
    body.location.z = 0.78 + 0.02 * math.sin(i * math.pi / 2)
    hub.rotation_euler.y = i * math.pi / 4
C.render_sprite(sys.argv[sys.argv.index("--") + 1] if "--" in sys.argv else r"C:\dev\game-studio\builds\example_robot.png", height_px=400, frames=4, pose=pose)
print("RENDER OK")
