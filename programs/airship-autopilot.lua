local gps = require("/programs/pgps")

local function ctl_left(set)
  
end

local function ctl_right(set)
  
end

local function ctl_forward(set)
  
end

local turning_radius = 250
local breaking_distance = 50

local function find_cross_tangent(x_1, y_1, r_1, dir_1, x_2, y_2, r_2)
  local m_x = (r_1 * x_2 + r_2 * x_1) / (r_1 + r_2)
  local m_y = (r_1 * y_2 + r_2 * y_1) / (r_1 + r_2)

  local c_x = x_2 - m_x
  local c_y = y_2 - m_y
  local c = math.sqrt(c_x*c_x + c_y*c_y)
  
  local a = math.asin(r_2/c)
  local d = math.sqrt(c*c - r_2*r_2)

  local w = 1
  if dir_1 == "right" then
    w = -1
  end
  
  local f_x = d * w * c_x / c
  local f_y = d * w * c_y / c

  local d_x = f_x * math.cos(a) - f_y * math.sin(a)
  local d_y = f_x * math.sin(a) + f_y * math.cos(a)

  local t = -r_1 / r_2
  
  return {
    x_1: m_x + d_x,
    y_1: m_y + d_y,
    x_2: m_x + d_x * t,
    y_2: m_y + d_y * t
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

  local w = 1
  if dir_1 == "left" then
    w = -1
  end
  
  local a = w * math.asin(r_1 / m)
  
  local f_x = d * c_x / c
  local f_y = d * c_y / c

  local d = math.sqrt(m*m - r_0 * r_0) / r_0
  local d_x = f_x * math.cos(a) - f_y * math.sin(a)
  local d_y = f_x * math.sin(a) + f_y * math.cos(a)

  return {
    x_1: x_1 - m_x + d_x * r_1,
    y_1: y_1 - m_y + d_y * r_1,
    x_2: x_1 - m_x + d_x * r_2,
    y_2: y_1 - m_y + d_y * r_2
  }
end

local function find_circles_tangent(x_1, y_1, r_1, dir_1, x_2, y_2, r_2, dir_2)
  local dx = x_1 - x_2
  local dy = y_1 - y_2
  local d = math.sqrt(dx*dx + dy*dy)
  if dir_1 == dir_2 and d > math.abs(r_1 - r_2) then
    local x_smaller, y_smaller, r_smaller, x_larger, y_larger, r_larger
    if r_1 <= r_2 then
      x_smaller = x_1
      y_smaller = y_1
      r_smaller = r_1
      x_larger = x_2
      y_larger = y_2
      r_larger = r_2
    else
      x_smaller = x_2
      y_smaller = y_2
      r_smaller = r_2
      x_larger = x_1
      y_larger = y_1
      r_larger = r_1
    end
    return find_side_tangent(x_smaller, y_smaller, r_smaller, dir_1, x_smaller, y_smaller, r_smaller)
  elseif d > r_1 + r_2 then
    return find_cross_tangent(x_1, y_1, r_1, dir_1, x_2, y_2, r_2)
  elseif d == r_1 + r_2 then
    local c_x = (r_1 * x_1 + r_2 * x_2) / (r_1 + r_2)
    local c_y = (r_1 * y_1 + r_2 * y_2) / (r_1 + r_2)
    return {x_1:c_x, y_1:c_y, x_2:c_x, y_2:c_y}
  end
  return nil
end

local function navigate(target_x, target_z, target_heading)
  ctl_forward(true)
  sleep(1)
  local current_x, current_y, current_z, dev = gps.locate()
  local last_x = current_x
  local last_z = current_z
  local arrived = false
  local heading_radians = 0
  local heading = 0
  while not arrived do
    sleep(0.05)
    current_x, current_y, current_z, dev = gps.locate()
    local delta_x = current_x - last_x
    local delta_z = current_z - last_z
    local delta_l = math.sqrt(delta_x * delta_x + delta_z * delta_z)
    local speed = delta_l * 20
    
    if delta_l > 0 then
      local heading_x = delta_x / delta_l
      local heading_z = delta_z / delta_l
      heading_radians = math.acos(-heading_z)
      if heading_x < 0 then
        heading_radians = math.pi*2-heading_radians
      end
      heading = heading_radians * 180.0 / math.pi
    end
    
    ctl_forward(delta_l > breaking_distance)
    arrived = speed < 0.1
  end
  ctl_forward(false)
  ctl_left(false)
  ctl_right(false)
end
