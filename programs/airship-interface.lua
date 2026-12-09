local cc_nft = require("cc.image.nft")

local modem = peripheral.wrap("top")
local turn_radius = 230

local term_w, term_h = term.getSize()
local img_w = math.floor(term_h * 3 / 2) - 2
local img_h = term_h - 2
local w = 2*img_w
local h = 3*img_h

local command = ""

local characters = {
  "\x80", "\x81", "\x82", "\x83", "\x84", "\x85", "\x86", "\x87",
  "\x88", "\x89", "\x8a", "\x8b", "\x8c", "\x8d", "\x8e", "\x8f",
  "\x90", "\x91", "\x92", "\x93", "\x94", "\x95", "\x96", "\x97",
  "\x98", "\x99", "\x9a", "\x9b", "\x9c", "\x9d", "\x9e", "\x9f"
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
            if raster[y][x] == 1 then
              char = bit.bor(char, bit.blshift(1, dx + 2*dy - 3))
            end
          end
        end
      end
      if bit.band(char, 0x20) ~= 0 then
        char = bit.band(bit.bnot(char), 0x1f)
        fg = c0
        bg = c1
      end
      row.foreground = row.foreground .. fg
      row.background = row.background .. bg
      row.text = row.text .. characters[char+1]
    end
    table.insert(nft, row)
  end
  return nft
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

local function draw_line(raster, x1, y1, x2, y2, bit)
  if math.floor(x1) == math.floor(x2) and math.floor(y1) == math.floor(y2) then
    local x = math.floor(x1)
    local y = math.floor(y1)
    if x >= 1 and x <= #(raster[1]) and y >= 1 and y <= #raster then
      raster[y][x] = bit
    end
    return
  end
  local dx = x2 - x1
  local dy = y2 - y1
  if math.abs(dx) >= math.abs(dy) then
    local xs, xe, ys, ye
    if x1 < x2 then
      xs = math.floor(x1)
      xe = math.floor(x2)
      ys = math.floor(y1)
      ye = math.floor(y2)
    else
      xs = math.floor(x2)
      xe = math.floor(x1)
      ys = math.floor(y2)
      ye = math.floor(y1)
    end
    local m = 1.0 * dy / dx
    local b = ys - xs * m
    for x = math.max(xs, 1), math.min(xe, #(raster[1])), 1 do
      local y = math.floor(m * x + b + 0.5)
      if y >= 1 and y <= #raster then
        raster[y][x] = bit
      end
    end
  else
    local xs, xe, ys, ye
    if y1 < y2 then
      xs = math.floor(x1)
      xe = math.floor(x2)
      ys = math.floor(y1)
      ye = math.floor(y2)
    else
      xs = math.floor(x2)
      xe = math.floor(x1)
      ys = math.floor(y2)
      ye = math.floor(y1)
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
  if angle2 < angle1 then
    angle2 = angle2 + math.pi*2
  end
  radius = radius + 0.5
  local w = #(raster[1])
  local h = #raster
  local mask = create_raster(w+2, h+2)
  for y = 1, h+2 do
    for x = 1, w+2 do
      local dx = x - cx - 1
      local dy = y - cy - 1
      if dx * dx + dy * dy <= radius * radius then
        mask[y][x] = 1
      end
    end
  end
  for y = 1, h do
    for x = 1, w do
      local dx = x - cx
      local dy = y - cy
      local d = math.sqrt(dx*dx + dy*dy)
      local ang = math.acos(-dy/d)
      if dx < 0 then
        ang = math.pi*2 - ang
      end
      if ang < angle1 then
        ang = ang + math.pi * 2
      end
      if mask[y+1][x+1] == 1 and (ang >= angle1 and ang <= angle2 or ang + 2*math.pi >= angle1 and ang + 2*math.pi <= angle2) then
        if mask[y+1][x] == 0 or mask[y+1][x+2] == 0 or mask[y][x+1] == 0 or mask[y+2][x+1] == 0 then
          raster[y][x] = bit
        end
      end
    end
  end
end

local function update_status(status)
  term.setTextColor(colors.white)
  term.setBackgroundColor(colors.black)

  term.setCursorPos(1, 1)
  for i = 1, term_w do
    term.write(" ")
  end

  term.setCursorPos(2, 1)
  term.write(("pos %d %d speed %.1f"):format(math.floor(status.x), math.floor(status.z), status.speed))

  local xmin, zmin, xmax, zmax
  local x = {status.x, status.path[1].x - turn_radius, status.path[1].x + turn_radius, status.path[2].x_1, status.path[2].x_2}
  local z = {status.z, status.path[1].z - turn_radius, status.path[1].z + turn_radius, status.path[2].y_1, status.path[2].y_2}
  if #status.path == 3 then
    table.insert(x, status.path[3].x - turn_radius)
    table.insert(x, status.path[3].x + turn_radius)
    table.insert(z, status.path[3].z - turn_radius)
    table.insert(z, status.path[3].z + turn_radius)
  end

  xmin = math.min(table.unpack(x))
  zmin = math.min(table.unpack(z))
  xmax = math.max(table.unpack(x))
  zmax = math.max(table.unpack(z))
  
  local dx = xmax - xmin
  local dz = zmax - zmin
  local scale = math.min(w/dx, h/dz)
  local ox = math.floor((w-dx*scale)/2)
  local oy = math.floor((h-dz*scale)/2)

  local raster = create_raster(w, h)

  local f, t

  if status.path[1].dir == "right" then
    f = 270 + status.path[1].from
    t = 270 + status.path[1].to
  else
    f = 90 + status.path[1].to
    t = 90 + status.path[1].from
  end
  draw_arc(raster, (status.path[1].x - xmin)*scale + ox, (status.path[1].z - zmin)*scale + oy, f*math.pi/180, t*math.pi/180, turn_radius*scale, 1)

  if #(status.path) == 3 then
    if status.path[3].dir == "right" then
      f = 270 + status.path[3].from
      t = 270 + status.path[3].to
    else
      f = 90 + status.path[3].to
      t = 90 + status.path[3].from
    end
    draw_arc(raster, (status.path[3].x - xmin)*scale + ox, (status.path[3].z - zmin)*scale + oy, f*math.pi/180, t*math.pi/180, turn_radius*scale, 1)
  end

  draw_line(raster, (status.path[2].x_1 - xmin) * scale + ox, (status.path[2].y_1 - zmin) * scale + oy, (status.path[2].x_2 - xmin) * scale + ox, (status.path[2].y_2 - zmin) * scale + oy, 1)

  local image = raster_to_nft(raster, "f", "3")

  local im_x = math.floor(((status.x - xmin) * scale + ox) / 2) + 1
  local im_y = math.floor(((status.z - zmin) * scale + oy) / 3) + 1

  local row = image[im_y]
  if row ~= nil then
    if im_x == 1 then
      row.background = "e" .. string.sub(row.background, 2, #row.background)
      row.text = " " .. string.sub(row.text, 2, #row.text)
    elseif im_x > 1 and im_x < #row.text then
      row.background = string.sub(row.background, 1, im_x-1) .. "e" .. string.sub(row.background, im_x+1, #row.background)
      row.text = string.sub(row.text, 1, im_x-1) .. " " .. string.sub(row.text, im_x+1, #row.text)
    elseif im_x == #row.text then
      row.background = string.sub(row.background, 1, im_x-1) .. "e"
      row.text = string.sub(row.text, 1, im_x-1) .. " "
    end
    
  end

  cc_nft.draw(image, 2, 2)
end

local function update_command()
  term.setTextColor(colors.white)
  term.setBackgroundColor(colors.black)

  term.setCursorPos(1, term_h)
  for i = 1, term_w do
    term.write(" ")
  end
  term.setCursorPos(3, term_h)

  term.write(command)
end

local function run_command(cmd)
  modem.transmit(29, os.getComputerID(), cmd)
end

modem.open(os.getComputerID())
term.clear()

while true do
  local evt = {os.pullEvent()}
  
  if evt[1] == "modem_message" then
    update_status(evt[5])
  elseif evt[1] == "key" then
    if evt[2] == keys.backspace then
      command = string.sub(command, 1, #command - 1)
    elseif evt[2] == keys.enter then
      run_command(command)
      command = ""
    end
    update_command()
  elseif evt[1] == "char" then
    if evt[2] ~= "\n" then
      command = command .. evt[2]
    end
    update_command()
  end
end