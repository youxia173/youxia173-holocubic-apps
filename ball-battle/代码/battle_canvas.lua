-- Canvas paths from the desktop weapons are projected onto a 192 px square.
-- Gradients use a representative stop; silhouettes and hit geometry retain
-- their world coordinates. No browser or external rendering service is used.
local drawLine,drawRect,drawText,drawName,drawPolyline=...
local C={}
C.__index=C
local floor,min,max,abs=math.floor,math.min,math.max,math.abs
local function limit(v,low,high) return max(low,min(high,v)) end
local function color(v)
  if type(v)=="table" then v=v.tint end
  if type(v)~="string" then return 0xffffff end
  if v:sub(1,1)=="#" then
    local h=v:sub(2,7)
    if #h==3 then h=h:gsub(".",function(x)return x..x end) end
    return tonumber(h,16) or 0xffffff
  end
  local r,g,b=v:match("rgba?%(%s*(%d+)%s*,%s*(%d+)%s*,%s*(%d+)")
  if r then return tonumber(r)*65536+tonumber(g)*256+tonumber(b) end
  return v=="black" and 0 or 0xf5e3ab
end
local function addColorStop(self,pos,tint)
  if not self.tint or (pos>=0.3 and pos<=0.7) then self.tint=tint end
end
local function gradient() return {addColorStop=addColorStop} end
C.createLinearGradient=gradient;C.createRadialGradient=gradient;C.createConicGradient=gradient
function C:reset()
  self.a,self.b,self.c,self.d,self.x,self.y=0.32,0,0,0.32,63,16
  self.strokeStyle,self.fillStyle,self.globalAlpha,self.lineWidth="#ffffff","#ffffff",1,2
  self.stack=self.stack or {};self.depth=0
  self.paths=self.paths or {};self.pathCount=0
  self.budget=180
end
function C:save()
  self.depth=self.depth+1
  local s=self.stack[self.depth]
  if not s then s={};self.stack[self.depth]=s end
  s[1],s[2],s[3],s[4],s[5],s[6]=self.a,self.b,self.c,self.d,self.x,self.y
  s[7],s[8],s[9],s[10]=self.strokeStyle,self.fillStyle,self.globalAlpha,self.lineWidth
end
function C:restore()
  local s=self.stack[self.depth]
  if s then
    self.a,self.b,self.c,self.d,self.x,self.y,self.strokeStyle,self.fillStyle,self.globalAlpha,self.lineWidth=table.unpack(s)
    self.depth=self.depth-1
  end
end
function C:translate(x,y)
  self.x,self.y=self.x+self.a*x+self.c*y,self.y+self.b*x+self.d*y
end
function C:rotate(t)
  local c,s=math.cos(t),math.sin(t)
  self.a,self.b,self.c,self.d=self.a*c+self.c*s,self.b*c+self.d*s,self.c*c-self.a*s,self.d*c-self.b*s
end
function C:scale(x,y) self.a,self.b,self.c,self.d=self.a*x,self.b*x,self.c*y,self.d*y end
function C:beginPath() self.pathCount=0 end
function C:newPath()
  local p=setmetatable({},C);p:reset();return p
end
local function newSubpath(self)
  local index=self.pathCount+1
  self.pathCount=index
  local p=self.paths[index]
  if not p then p={};self.paths[index]=p end
  p.n=0
  return p
end
function C:moveTo(x,y)
  if self.budget<=0 then return end
  newSubpath(self)
  self:lineTo(x,y)
end
function C:lineTo(x,y)
  if self.budget<=0 then return end
  local p=self.paths[self.pathCount] or newSubpath(self)
  local n=p.n
  p[n+1]=limit(floor(self.x+self.a*x+self.c*y+0.5),63,255)
  p[n+2]=limit(floor(self.y+self.b*x+self.d*y+0.5),16,208)
  p.n=n+2
end
function C:closePath()
  local p=self.paths[self.pathCount]
  if p and p.n>=4 and self.budget>0 then
    p[p.n+1],p[p.n+2]=p[1],p[2];p.n=p.n+2
  end
end
function C:rect(x,y,w,h)
  self:moveTo(x,y);self:lineTo(x+w,y);self:lineTo(x+w,y+h);self:lineTo(x,y+h);self:closePath()
end
C.roundRect=C.rect
local circles={}
function C:ellipse(x,y,rx,ry,angle,a,b,reverse)
  if self.budget<=0 then return end
  local span=b-a
  if abs(span)>=6.28 then span=reverse and -2*math.pi or 2*math.pi
  elseif reverse and span>0 then span=span-2*math.pi
  elseif not reverse and span<0 then span=span+2*math.pi end
  local count=limit(math.ceil(abs(span)*max(rx,ry)*0.07),3,16)
  -- The desktop particle and weapon art repeatedly uses complete circles.
  -- Only 14 segment counts are possible, independent of the radius.
  if a==0 and angle==0 and span==2*math.pi then
    local unit=circles[count]
    if not unit then
      unit={};circles[count]=unit
      for i=0,count do
        local t=span*i/count
        unit[i*2+1],unit[i*2+2]=math.cos(t),math.sin(t)
      end
    end
    for i=1,#unit,2 do self:lineTo(x+rx*unit[i],y+ry*unit[i+1]) end
    return
  end
  local c,s=math.cos(angle),math.sin(angle)
  for i=0,count do
    local u,v=rx*math.cos(a+span*i/count),ry*math.sin(a+span*i/count)
    self:lineTo(x+c*u-s*v,y+s*u+c*v)
  end
end
function C:arc(x,y,r,a,b,rev) self:ellipse(x,y,r,r,0,a,b,rev) end
function C:quadraticCurveTo(cx,cy,x,y) self:lineTo((cx+x)/2,(cy+y)/2);self:lineTo(x,y) end
function C:bezierCurveTo(ax,ay,bx,by,x,y) self:lineTo((ax+bx)/2,(ay+by)/2);self:lineTo(x,y) end
function C:arcTo(x,y,u,v) self:lineTo(x,y);self:lineTo(u,v) end
function C:clip() end
function C:setLineDash() end
local function paint(self,path,fill)
  if self.globalAlpha<0.10 or self.budget<=0 then return end
  local col=color(fill and self.fillStyle or self.strokeStyle)
  local width=limit(floor(self.lineWidth*0.32+0.5),1,12)
  local source=type(path)=="table" and path or self
  for i=1,source.pathCount do
    local p=source.paths[i]
    if p.n>=4 then
      local l,r,t,b=p[1],p[1],p[2],p[2]
      if fill then
        for k=3,p.n,2 do
          l=min(l,p[k]);r=max(r,p[k]);t=min(t,p[k+1]);b=max(b,p[k+1])
          if r-l>=12 or b-t>=12 then break end
        end
      end
      if fill and r-l<12 and b-t<12 then
        drawRect(l,t,max(1,r-l),max(1,b-t),col,min(3,floor((r-l)/3)))
        self.budget=self.budget-1
      else
        for k=3,p.n,2 do
          if p[k]~=p[k-2] or p[k+1]~=p[k-1] then
            drawLine(p[k-2],p[k-1],p[k],p[k+1],col,width)
            self.budget=self.budget-1
            if self.budget<=0 then return end
          end
        end
        if fill then drawLine(p[p.n-1],p[p.n],p[1],p[2],col,1) end
      end
    end
  end
end
function C:fill(p) paint(self,p,true) end
function C:stroke(p) paint(self,p,false) end
-- Volcano's long strokes use one native call, with the same segment budget,
-- rounded coordinates, skipped zero-length edges and clipping as paint().
function C:strokeBatched()
  if not drawPolyline then return paint(self,nil,false) end
  if self.globalAlpha<0.10 or self.budget<=0 then return end
  local col=color(self.strokeStyle)
  local width=limit(floor(self.lineWidth*0.32+0.5),1,12)
  local points=self.batchPoints or {};self.batchPoints=points
  for i=1,self.pathCount do
    local p=self.paths[i]
    if p.n>=4 then
      local n=1;points[1],points[2]=p[1],p[2]
      for k=3,p.n,2 do
        if p[k]~=p[k-2] or p[k+1]~=p[k-1] then
          n=n+1;points[n*2-1],points[n*2]=p[k],p[k+1]
          self.budget=self.budget-1
          if self.budget<=0 then break end
        end
      end
      if n>1 then drawPolyline(points,n,col,width) end
      if self.budget<=0 then return end
    end
  end
end

local function paintRect(self,x,y,w,h,fill)
  local paths,count=self.paths,self.pathCount
  self.scratchPaths=self.scratchPaths or {}
  self.paths,self.pathCount=self.scratchPaths,0
  self:rect(x,y,w,h);paint(self,nil,fill)
  self.paths,self.pathCount=paths,count
end
function C:fillRect(x,y,w,h)
  if self.budget<=0 or self.globalAlpha<0.1 then return end
  if abs(self.b)+abs(self.c)<0.0001 then
    local l=limit(floor(self.x+self.a*x),63,255); local t=limit(floor(self.y+self.d*y),16,208)
    local r=limit(floor(self.x+self.a*(x+w)),63,255);local b=limit(floor(self.y+self.d*(y+h)),16,208)
    drawRect(min(l,r),min(t,b),max(1,abs(r-l)),max(1,abs(b-t)),color(self.fillStyle),0)
    self.budget=self.budget-1
  else paintRect(self,x,y,w,h,true) end
end
function C:strokeRect(x,y,w,h)
  if self.budget>0 and self.globalAlpha>=0.1 then paintRect(self,x,y,w,h,false) end
end
function C:fillText(s,x,y)
  if self.budget<=0 then return end
  local px=limit(floor(self.x+self.a*x+self.c*y),70,250)
  local py=limit(floor(self.y+self.b*x+self.d*y)-6,16,196)
  drawText(px-14,py,28,tostring(s),color(self.fillStyle),LV_FONT_MONTSERRAT_12 or 12)
  self.budget=self.budget-1
end
function C:strokeText() end
-- Combat sprites smaller than a dozen screen pixels use native primitives.
-- Radius and endpoints are in world units; line thickness is in screen pixels.
function C:disc(x,y,r,col)
  if self.budget<=0 or self.globalAlpha<0.1 or r<=0 then return end
  local px=floor(self.x+self.a*x+self.c*y+0.5)
  local py=floor(self.y+self.b*x+self.d*y+0.5)
  local radius=max(1,floor(r*0.32+0.5))
  local l,t=max(63,px-radius),max(16,py-radius)
  local right,bottom=min(255,px+radius),min(208,py+radius)
  if right>=l and bottom>=t then
    drawRect(l,t,right-l+1,bottom-t+1,col,radius)
    self.budget=self.budget-1
  end
end
function C:segment(x,y,u,v,col,width)
  if self.budget<=0 or self.globalAlpha<0.1 then return end
  drawLine(limit(floor(self.x+self.a*x+self.c*y+0.5),63,255),
    limit(floor(self.y+self.b*x+self.d*y+0.5),16,208),
    limit(floor(self.x+self.a*u+self.c*v+0.5),63,255),
    limit(floor(self.y+self.b*u+self.d*v+0.5),16,208),col,width)
  self.budget=self.budget-1
end
function C:fighterName(id,x,y)
  if self.budget<=0 or self.globalAlpha<0.1 then return end
  local px=limit(floor(self.x+self.a*x+self.c*y)-49,63,157)
  local py=limit(floor(self.y+self.b*x+self.d*y)-16,16,188)
  drawName(px,py,id)
  self.budget=self.budget-1
end
local ctx=setmetatable({},C);ctx:reset()
return ctx
