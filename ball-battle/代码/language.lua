local resources=...
-- Match the system settings locations and locale aliases used by Gold Miner.
local codec=json or sjson
if ((resources and resources.read) or (file and file.getcontents)) and codec and codec.decode then
  for _,path in ipairs({"/sd/apps/settings.json","/sd/settings.json"}) do
    local ok,raw=pcall(resources and resources.read or file.getcontents,path)
    if ok and type(raw)=="string" and raw~="" then
      local parsed,doc=pcall(codec.decode,raw)
      if parsed and type(doc)=="table" then
        local lang=tostring(doc.language or doc.locale or doc.lang or ""):lower():gsub("_","-")
        if lang=="en" or lang:match("^en%-") then return "en/" end
        if lang=="ja" or lang:match("^ja%-") then return "ja/" end
        if lang=="zh-tw" or lang=="zh-hk" or lang=="zh-mo" or lang:match("^zh%-hant") then return "tw/" end
        if lang~="" then break end
      end
    end
  end
end
return ""
