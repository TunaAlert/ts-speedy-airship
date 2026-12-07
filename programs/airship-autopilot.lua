local pgps = require("/programs/pgps")
local json = require("/programs/api/json")

local wired_modem = peripheral.wrap("front")
local id = os.getComputerID()
local interface_id = 0

local turn_radius = 230
local breaking_distance = 66
local max_allowed_deviation = 2

local function ctl_left(set)
  redstone.setOutput("left", set)
end

local function ctl_right(set)
  redstone.setOutput("right", set)
end

local function ctl_forward(set)
  redstone.setOutput("top", set)
end

local function stop()
  ctl_forward(false)
  ctl_left(false)
  ctl_right(false)
end

local function find_cross_tangent(x_1, y_1, r_1, dir_1, x_2, y_2, r_2)
  local m_x = (r_1 * x_2 + r_2 * x_1) / (r_1 + r_2)
  local m_y = (r_1 * y_2 + r_2 * y_1) / (r_1 + r_2)

  local c_x = x_2 - m_x
  local c_y = y_2 - m_y
  local c = math.sqrt(c_x*c_x + c_y*c_y)
  
  if c < r_2 then
    return nil
  end

  local w = 1
  if dir_1 == "right" then
    w = -1
  end
  
  local a = w * math.asin(r_2/c)
  local d = math.sqrt(c*c - r_2*r_2)

  local f_x = d * c_x / c
  local f_y = d * c_y / c

  local d_x = f_x * math.cos(a) - f_y * math.sin(a)
  local d_y = f_x * math.sin(a) + f_y * math.cos(a)

  local t = -r_1 / r_2
  
  return {
    x_1 = m_x + d_x * t,
    y_1 = m_y + d_y * t,
    x_2 = m_x + d_x,
    y_2 = m_y + d_y
  }
end

local function find_side_tangent(x_1, y_1, r_1, dir_1, x_2, y_2, r_2)
  local c_x = x_2 - x_1
  local c_y = y_2 - y_1
  local c = math.sqrt(c_x*c_x + c_y*c_y)
  
  local s_x = c_x / (r_2 - r_1)
  local s_y = c_y / (r_2 - r_1)

  local m_x = r_1 * s_x
  local m_y = r_1 * s_y
  local m = math.sqrt(m_x*m_x + m_y * m_y)

  if m < r_1 then
    return nil
  end

  local w = 1
  if dir_1 == "left" then
    w = -1
  end
  
  local a = w * math.asin(r_1 / m)
  local d = math.sqrt(m*m - r_1 * r_1) / r_1

  local f_x = d * c_x / c
  local f_y = d * c_y / c

  local d_x = f_x * math.cos(a) - f_y * math.sin(a)
  local d_y = f_x * math.sin(a) + f_y * math.cos(a)

  return {
    x_1 = x_1 - m_x + d_x * r_1,
    y_1 = y_1 - m_y + d_y * r_1,
    x_2 = x_1 - m_x + d_x * r_2,
    y_2 = y_1 - m_y + d_y * r_2
  }
end

local function find_side_tangent_equal_radius(x_1, y_1, r, dir, x_2, y_2)
  local c_x = x_2 - x_1
  local c_y = y_2 - y_1
  local c = math.sqrt(c_x*c_x + c_y*c_y)

  local n_x = c_y/c
  local n_y = -c_x/c

  local w = 1
  if dir == "left" then
    w = -1
  end
  
  return {
    x_1 = x_1 + w * n_x * r,
    y_1 = y_1 + w * n_y * r,
    x_2 = x_2 + w * n_x * r,
    y_2 = y_2 + w * n_y * r
  }
end

local function find_tangent(c_x, c_y, r, dir, t_x, t_y)
  local m_x = c_x - t_x
  local m_y = c_y - t_y
  local m = math.sqrt(m_x*m_x + m_y*m_y)

  if m < r then
    return nil
  end

  local w = 1
  if dir == "left" then
    w = -1
  end

  local a = w * math.asin(r / m)
  local d = math.sqrt(m*m - r*r)

  local f_x = d * m_x/m
  local f_y = d * m_y/m

  local d_x = f_x * math.cos(a) - f_y * math.sin(a)
  local d_y = f_x * math.sin(a) + f_y * math.cos(a)

  return {
    x_1 = t_x + d_x,
    y_1 = t_y + d_y,
    x_2 = t_x,
    y_2 = t_y
  }
end

local function find_circles_tangent(x_1, y_1, r_1, dir_1, x_2, y_2, r_2, dir_2)
  local dx = x_1 - x_2
  local dy = y_1 - y_2
  local d = math.sqrt(dx*dx + dy*dy)
  if (dir_1 == dir_2 or dir_1 == "" or dir_2 == "") and d > math.abs(r_1 - r_2) then
    local x_smaller, y_smaller, r_smaller, x_larger, y_larger, r_larger, dir, inv
    if r_1 <= r_2 then
      x_smaller = x_1
      y_smaller = y_1
      r_smaller = r_1
      x_larger = x_2
      y_larger = y_2
      r_larger = r_2
      dir = dir_2
      inv = false
    else
      x_smaller = x_2
      y_smaller = y_2
      r_smaller = r_2
      x_larger = x_1
      y_larger = y_1
      r_larger = r_1
      dir = dir_1
      inv = true
    end
    local tangent
    if r_smaller == 0 then
      tangent = find_tangent(x_larger, y_larger, r_larger, dir, x_smaller, y_smaller)
      inv = not inv
    elseif r_larger == r_smaller then
      tangent = find_side_tangent_equal_radius(x_smaller, y_smaller, r_smaller, dir_1, x_larger, y_larger)
    else
      tangent = find_side_tangent(x_smaller, y_smaller, r_smaller, dir_1, x_larger, y_larger, r_larger)
    end
    if not tangent then
      return tangent
    end
    if inv then
      return {x_1 = tangent.x_2, y_1 = tangent.y_2, x_2 = tangent.x_1, y_2 = tangent.y_1}
    end
    return tangent
  elseif d > r_1 + r_2 then
    return find_cross_tangent(x_1, y_1, r_1, dir_1, x_2, y_2, r_2)
  elseif d == r_1 + r_2 then
    local c_x = (r_2 * x_1 + r_1 * x_2) / (r_1 + r_2)
    local c_y = (r_2 * y_1 + r_1 * y_2) / (r_1 + r_2)
    return {
      x_1 = c_x,
      y_1 = c_y,
      x_2 = c_x,
      y_2 = c_y
    }
  end
  return nil
end

local function compute_heading(d_x, d_z)
  local l = math.sqrt(d_x*d_x + d_z*d_z)
  local heading_x = d_x / l
  local heading_z = d_z / l
  local heading_radians = math.acos(-heading_z)
  if heading_x < 0 then
    heading_radians = math.pi*2-heading_radians
  end
  return heading_radians * 180.0 / math.pi
end

local function find_length(path)
  local arc_deg_1
  local arc_deg_2

  if path[1].dir == "left" then
    arc_deg_1 = (path[1].from+360 - path[1].to) % 360
  else
    arc_deg_1 = (path[1].to+360 - path[1].from) % 360
  end
  if path[3] then
    if path[3].dir == "left" then
      arc_deg_2 = (path[3].from+360 - path[3].to) % 360
    else
      arc_deg_2 = (path[3].to+360 - path[3].from) % 360
    end
  else
    arc_deg_2 = 0
  end

  local d_x = path[2].x_2 - path[2].x_1
  local d_z = path[2].y_2 - path[2].y_1

  local arc_length_1 = (arc_deg_1 * math.pi / 180.0) * turn_radius
  local arc_length_2 = (arc_deg_2 * math.pi / 180.0) * turn_radius
  local straight_length = math.sqrt(d_x*d_x + d_z*d_z)

  return arc_length_1 + arc_length_2 + straight_length
end

local function compute_path(x, z, h, t_x, t_z, t_h)
  local h_rad = h * math.pi / 180.0
  
  local start_centers = {
    {
      x = x - math.cos(h_rad) * turn_radius,
      z = z - math.sin(h_rad) * turn_radius,
      r = turn_radius,
      dir = "left"
    },
    {
      x = x + math.cos(h_rad) * turn_radius,
      z = z + math.sin(h_rad) * turn_radius,
      r = turn_radius,
      dir = "right"
    },
  }
  local end_centers
  
  if t_h then
    local t_h_rad = t_h * math.pi / 180.0
    end_centers = {
      {
        x = t_x - math.cos(t_h_rad) * turn_radius,
        z = t_z - math.sin(t_h_rad) * turn_radius,
        r = turn_radius,
        dir = "left"
      },
      {
        x = t_x + math.cos(t_h_rad) * turn_radius,
        z = t_z + math.sin(t_h_rad) * turn_radius,
        r = turn_radius,
        dir = "right"
      },
    }
  else
    end_centers = {
      {
        x = t_x,
        z = t_z,
        r = 0,
        dir = ""
      }
    }
  end
  
  local path_candidates = {}

  for si = 1, 2 do
    for ei = 1, #end_centers do
      local x_1 = start_centers[si].x
      local z_1 = start_centers[si].z
      local r_1 = start_centers[si].r
      local dir_1 = start_centers[si].dir
      local x_2 = end_centers[ei].x
      local z_2 = end_centers[ei].z
      local r_2 = end_centers[ei].r
      local dir_2 = end_centers[ei].dir
      local tangent = find_circles_tangent(x_1, z_1, r_1, dir_1, x_2, z_2, r_2, dir_2)

      if tangent then
        local t_heading = compute_heading(tangent.x_2 - tangent.x_1, tangent.y_2 - tangent.y_1)
        local p = {
          {
            dir = dir_1,
            from = h,
            to = t_heading,
            x = x_1,
            z = z_1
          },
          tangent,
          {
            dir = dir_2,
            from = t_heading,
            to = t_h,
            x = x_2,
            z = z_2
          }
        }
        if r_2 == 0 then
          p[3] = nil
        end
        table.insert(path_candidates, p)
      end
    end
  end

  local shortest_index = 1
  local shortest_length = find_length(path_candidates[1])

  for i=2, #path_candidates do
    local length = find_length(path_candidates[i])
    if length < shortest_length then
      shortest_index = i
      shortest_length = length
    end
  end

  return path_candidates[shortest_index]
end

local function distance_to_arc(x, z, arc)
  local d_x = x - arc.x
  local d_z = z - arc.z
  local d = math.sqrt(d_x*d_x + d_z*d_z)

  local h = math.acos(-d_z/d) * 180.0 / math.pi
  if d_x < 0 then
    h = 360 - h
  end
  h = (360 + h) % 360

  if arc.dir == "right" then
    h = (h + 90) % 360
    local f = arc.from
    local t = arc.to
    if t < f then
      t = t + 360
    end
    if (h > f and h < t) or (h+360 > f and h+360 < t) then
      return math.abs(d - turn_radius)
    else
      d_x = x - (arc.x - turn_radius * math.cos(f * math.pi / 180.0))
      d_z = z - (arc.z - turn_radius * math.sin(f * math.pi / 180.0))
      local d1 = math.sqrt(d_x*d_x + d_z*d_z)

      d_x = x - (arc.x - turn_radius * math.cos(t * math.pi / 180.0))
      d_z = z - (arc.z - turn_radius * math.sin(t * math.pi / 180.0))
      local d2 = math.sqrt(d_x*d_x + d_z*d_z)
      return math.min(d1, d2)
    end
  else
    h = (h + 270) % 360
    local f = arc.from
    local t = arc.to
    if t > f then
      f = f + 360
    end
    if (h < f and h > t) or (h+360 < f and h+360 > t) then
      return math.abs(d - turn_radius)
    else
      d_x = x - (arc.x + turn_radius * math.cos(f * math.pi / 180.0))
      d_z = z - (arc.z + turn_radius * math.sin(f * math.pi / 180.0))
      local d1 = math.sqrt(d_x*d_x + d_z*d_z)

      d_x = x - (arc.x + turn_radius * math.cos(t * math.pi / 180.0))
      d_z = z - (arc.z + turn_radius * math.sin(t * math.pi / 180.0))
      local d2 = math.sqrt(d_x*d_x + d_z*d_z)
      return math.min(d1, d2)
    end
  end
end

local function distance_to_segment(x, z, segment)
  local o_x = segment.x_1
  local o_z = segment.y_1

  local v_x = segment.x_2 - o_x
  local v_z = segment.y_2 - o_z
  local v2 = v_x*v_x + v_z*v_z

  local a_x = x - o_x
  local a_z = z - o_z

  local t = (a_x*v_x + a_z*v_z) / v2
  t = math.max(math.min(t, 1), 0)

  local t_x = o_x + t * v_x
  local t_z = o_z + t * v_z
  local d_x = x - t_x
  local d_z = z - t_z
  return math.sqrt(d_x*d_x + d_z*d_z)
end

local function find_shortest_distace(x, z, path)
  local shortest_dist = distance_to_arc(x, z, path[1])
  local dir = path[1].dir
  print(("distance to arc 1: %.2f"):format(shortest_dist))

  if #path == 3 then
    local d = distance_to_arc(x, z, path[3])
    print(("distance to arc 2: %.2f"):format(d))

    if d < shortest_dist then
      shortest_dist = d
      dir = path[3].dir
    end
  end

  local d = distance_to_segment(x, z, path[2])
  print(("distance to straight: %.2f"):format(d))

  if d <= shortest_dist then
    shortest_dist = d
    dir = ""
  end

  return shortest_dist, dir
end

local function parse_command(message)
  if message == "abort" then
    return "abort"
  end

  local args = {}
  for str in string.gmatch(message, "([^ ]+)") do
    table.insert(args, str)
  end

  if #args == 0 then
    return nil
  end

  if args[1] == "navigate" then
    if #args < 3 then
      return nil
    end
    local x = tonumber(args[2])
    local z = tonumber(args[3])
    local h = nil
    if #args >= 4 then
      h = tonumber(args[4])
    end
    return "navigate", x, z, h
  end

  return nil
end

local function navigate(target_x, target_z, target_heading)
  if not wired_modem.isOpen(id) then
    wired_modem.open(id)
  end

  local current_x, current_y, current_z, dev
  while current_x ~= current_x or current_x == nil do
    current_x, current_y, current_z, dev = pgps.locate(6, 0.1)
  end
  local last_x = current_x
  local last_z = current_z

  local last_time = os.epoch() / 72000
  local trip_start = last_time

  ctl_forward(true)
  sleep(3)
  current_x = nil
  while current_x ~= current_x or current_x == nil do
    current_x, current_y, current_z, dev = pgps.locate(6, 0.1)
  end

  local this_time = os.epoch() / 72000
  local time_delta = this_time - last_time

  local arrived = false
  local aborted = false
  local heading = compute_heading(current_x - last_x, current_z - last_z)
  local path = compute_path(current_x, current_z, heading, target_x, target_z, target_heading)
  
  local delta_x = current_x - last_x
  local delta_z = current_z - last_z
  local delta_l = math.sqrt(delta_x * delta_x + delta_z * delta_z)
  local speed = delta_l / time_delta

  last_x = current_x
  last_z = current_z

  while not arrived and not aborted do
    sleep(0.2)
    local timer = os.startTimer(0.1)
    local event, side, channel, replyChannel, message
    repeat
      event, side, channel, replyChannel, message = os.pullEvent()
    until (event == "modem_message" and channel == id and side == "front") or (event == "timer" and side == timer)

    if event == "modem_message" then
      local cmd = parse_command(message)
      aborted = cmd == "abort"
      print("navigation aborted")
    end

    os.cancelTimer(timer)

    current_x = nil
    while current_x ~= current_x or current_x == nil do
      current_x, current_y, current_z, dev = pgps.locate(6, 0.05)

      this_time = os.epoch() / 72000
      time_delta = this_time - last_time

      delta_x = current_x - last_x
      delta_z = current_z - last_z
      delta_l = math.sqrt(delta_x * delta_x + delta_z * delta_z)
      speed = delta_l / time_delta

      if speed > 15 then
        current_x = nil
      end
    end

    if delta_l > 0 then
      heading = compute_heading(delta_x, delta_z)
    end
    last_x = current_x
    last_z = current_z
    last_time = this_time

    local d_t_x = target_x - current_x
    local d_t_z = target_z - current_z
    local d_t = math.sqrt(d_t_x*d_t_x + d_t_z*d_t_z)

    local dev, dir = find_shortest_distace(current_x, current_z, path)

    print(("%d: pos=(%.1f %.1f) dev=%.1f spd=%.1f hd=%d"):format(this_time-trip_start, current_x, current_z, dev, speed, heading))

    if dev > max_allowed_deviation then
      path = compute_path(current_x, current_z, heading, target_x, target_z, target_heading)
      dev, dir = find_shortest_distace(current_x, current_z, path)
    end
    if dir == "" then
      local vx = path[2].x_2 - path[2].x_1
      local vz = path[2].y_2 - path[2].y_1
      local tangent_heading = compute_heading(vx, vz)
      local dheading = (tangent_heading - heading + 540) % 360 - 180
      if dheading < -1 then
        dir = "left"
      elseif dheading > 1 then
        dir = "right"
      end
    end

    ctl_left(dir == "left")
    ctl_right(dir == "right")
    ctl_forward(d_t > breaking_distance)
    
    arrived = speed < 0.1

    local status = {
      x = current_x,
      y = current_y,
      z = current_z,
      speed = speed,
      heading = heading,
      path = path
    }

    local status_message = json.encode(status)
    local handle = io.open("/debug_status.json", "w")
    handle:write(status_message)
    handle:close()

    wired_modem.transmit(interface_id, id, status_message)
  end
  stop()
end

local function standby()
  wired_modem.open(id)
  while true do
    local event, side, channel, reply_channel, message
    repeat
      event, side, channel, reply_channel, message = os.pullEvent("modem_message")
    until channel == id and side == "front"

    interface_id = reply_channel

    local cmd = {parse_command(message)}


    if #cmd > 0 then
      if cmd[1] == "navigate" then
        navigate(cmd[2], cmd[3], cmd[4])
      end
    end
  end
end

if #arg > 0 then
  local cmd = {parse_command(table.concat(arg, " "))}
  if #cmd > 0 then
    if cmd[1] == "navigate" then
      navigate(cmd[2], cmd[3], cmd[4])
    elseif cmd[1] == "abort" then
      stop()
    end
  end
else
  return {
    standby = standby,
    navigate = navigate,
    stop = stop
  }
end
