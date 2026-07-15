import json
from pathlib import Path

luau = """local cam = Vector3.new(91, 64, 177)
local walls = {}
for _, inst in workspace:GetDescendants() do
  if inst:IsA('BasePart') and (inst.Name == 'SightWall' or inst.Name == 'EscapeBeam' or string.find(inst.Name, 'WallBoard') or string.find(inst.Name, 'Magenta')) then
    local d = (inst.Position - cam).Magnitude
    if d < 280 then
      local c = inst.Color
      table.insert(walls, {
        path = inst:GetFullName(),
        name = inst.Name,
        d = math.floor(d),
        size = string.format('%.1f,%.1f,%.1f', inst.Size.X, inst.Size.Y, inst.Size.Z),
        pos = string.format('%.0f,%.0f,%.0f', inst.Position.X, inst.Position.Y, inst.Position.Z),
        color = string.format('%d,%d,%d', math.floor(c.R*255+0.5), math.floor(c.G*255+0.5), math.floor(c.B*255+0.5)),
      })
    end
  end
end
table.sort(walls, function(a,b) return a.d < b.d end)
return walls"""

calls = [
  {"name":"set_active_studio","arguments":{"studio_id":"c36ebdc5-0896-48b9-8ca9-e7656206a046"}},
  {"name":"execute_luau","timeoutMs":45000,"arguments":{"datamodel_type":"Server","code":luau}},
]
path = Path(r"C:\Users\super\OneDrive\Desktop\bella_game_try3\scripts\_tmp_sightwalls.json")
path.write_text(json.dumps(calls), encoding="utf-8")
print(path.read_bytes()[:8])