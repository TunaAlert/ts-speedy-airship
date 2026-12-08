local cc_nft = require("cc.image.nft")

local characters = {
  "\u{80}",
  "\u{81}",
  "\u{82}",
  "\u{83}",
  "\u{84}",
  "\u{85}",
  "\u{86}",
  "\u{87}",
  "\u{88}",
  "\u{89}",
  "\u{8a}",
  "\u{8b}",
  "\u{8c}",
  "\u{8d}",
  "\u{8e}",
  "\u{8f}",
  "\u{90}",
  "\u{91}",
  "\u{92}",
  "\u{93}",
  "\u{94}",
  "\u{95}",
  "\u{96}",
  "\u{97}",
  "\u{98}",
  "\u{99}",
  "\u{9a}",
  "\u{9b}",
  "\u{9c}",
  "\u{9d}",
  "\u{9e}",
  "\u{9f}"
}

local function raster_to_nft(raster, c0, c1)
  local raster_w = #(raster[1])
  local raster_h = #raster
  local nft_w = math.ceil(raster_w/2.0)
  local nft_h = math.ceil(raster_h/3.0)

  local nft = {}

  for nft_y = 1, nft_h do
    local row = {foreground = "", background = "", text = ""}
    for nft_x = 1, nft_w do
      local char = 0
      local fg = c1
      local bg = c0
      for dy = 1, 3 do
        for dx = 1, 2 do
          local x = nft_x * 2 + dx - 2
          local y = nft_y * 3 + dy - 3
          if x <= raster_w and y <= raster_h then
            if raster[y][x] then
              char = char | (1 << (dx + 2*dy - 3))
            end
          end
        end
      end
      if char & 0x10 then
        char = (~char) & 0x1f
        fg = c0
        bg = c1
      end
      row.foreground = row.foreground .. fg
      row.background = row.background .. bg
      row.text = row.text .. characters[char]
    end
    table.insert(nft, row)
  end
  return nft
end

local function draw_line(raster, x1, y1, x2, y2, bit)
  local dx = x2 - x1
  local dy = y2 - y1
  if math.abs(dx) >= math.abs(dy) then
    local xs, xe, ys, ye
    if x1 < x2 then
      xs = x1
      xe = x2
      ys = y1
      ye = y2
    else
      xs = x2
      xe = x1
      ys = y2
      ye = y1
    end
    local m = 1.0 * dy / dx
    local b = ys - xs * m
    for x = math.max(xs, 1), math.min(xe, #(raster[1])), 1 do
      local y = math.floor(m * x + b + 0.5)
      if y >= 1 and y < #raster then
        raster[y][x] = bit
      end
    end
  else
    local xs, xe, ys, ye
    if y1 < y2 then
      xs = x1
      xe = x2
      ys = y1
      ye = y2
    else
      xs = x2
      xe = x1
      ys = y2
      ye = y1
    end
    local m = 1.0 * dx / dy
    local b = xs - ys * m
    for y = math.max(ys, 1), math.min(ye, #raster), 1 do
      local x = math.floor(m * y + b + 0.5)
      if x >= 1 and x <= #(raster[y]) then
        raster[y][x] = bit
      end
    end
  end
end

local function draw_arc(raster, cx, cy, angle1, angle2, radius, bit)
  local lx, ly, tx, ty
  local radians = (angle2 - angle1 + math.pi*2) % (math.pi*2)
  local steps = math.ceil(radians / 0.05)
  local step_size = radians / steps
  lx = cx + math.sin(angle1) * radius
  ly = cy - math.cos(angle1) * radius
  for i = 2, steps do
    tx = cx + math.sin(angle1 + step_size * i) * radius
    ty = cy - math.cos(angle1 + step_size * i) * radius
    draw_line(raster, lx, ly, tx, ty, bit)
    lx = tx
    ly = ty
  end
end

local function create_raster(w, h)
  local raster = {}
  for y = 1, h do
    local row = {}
    for x = 1, w do
      table.insert(row, 0)
    end
    table.insert(raster, row)
  end
  return raster
end

local raster = create_raster(30, 30)

draw_arc(raster, 15, 15, math.pi/2, math.pi*4/3, 10, 1)

local image = raster_to_nft(raster, "7", "3")

cc_nft.draw(image, 1, 1)