-- Headless Roblox mock with real Roblox datatypes from Lune.
local roblox,luau,serde,fs=require('@lune/roblox'),require('@lune/luau'),require('@lune/serde'),require('@lune/fs')
local Runtime={}
function Runtime.new(options)
    options=options or {}
    local env={}
    for _,key in ipairs({'Color3','Vector2','Vector3','UDim','UDim2','Enum','CFrame','ColorSequence','ColorSequenceKeypoint','NumberSequence','NumberSequenceKeypoint','Font'}) do env[key]=roblox[key] end
    local pending,now={},0
    local function signal()
        local s={Listeners={}}
        function s:Connect(fn)
            local c={Connected=true};function c:Disconnect() self.Connected=false end
            self.Listeners[#self.Listeners+1]={c,fn};return c
        end
        function s:Fire(...) for _,listener in ipairs(table.clone(self.Listeners)) do if listener[1].Connected then listener[2](...) end end end
        function s:Once(fn) local c;c=self:Connect(function(...) c:Disconnect();fn(...) end);return c end
        function s:Wait() return coroutine.yield() end
        return s
    end
    env.task={}
    function env.task.spawn(fn,...)
        local thread=type(fn)=='thread' and fn or coroutine.create(fn)
        local ok,err=coroutine.resume(thread,...);assert(ok,err);return thread
    end
    function env.task.delay(delay,fn,...)
        local thread=coroutine.create(fn);pending[#pending+1]={Due=now+delay,Thread=thread,Args=table.pack(...)};return thread
    end
    function env.task.defer(fn,...) return env.task.delay(0,fn,...) end
    function env.task.wait(delay)
        pending[#pending+1]={Due=now+(delay or 1/60),Thread=coroutine.running(),Args=table.pack(delay or 1/60)}
        return coroutine.yield()
    end
    function env.task.cancel(thread) if coroutine.status(thread)~='dead' then coroutine.close(thread) end end
    function env.advance(seconds)
        local target=now+seconds;local count=0
        while true do
            table.sort(pending,function(a,b) return a.Due<b.Due end)
            if not pending[1] or pending[1].Due>target then break end
            local event=table.remove(pending,1);now=event.Due
            if coroutine.status(event.Thread)=='suspended' then env.task.spawn(event.Thread,table.unpack(event.Args,1,event.Args.n)) end
            count+=1;assert(count<10000,'Unsettled scheduler')
        end
        now=target
    end
    env.os=setmetatable({clock=function() return now end},{__index=os});env.tick=function() return now end
    env.warn=function(...) if options.verbose then print('WARN',...) end end
    local eventNames={ChildAdded=true,ChildRemoved=true,Destroying=true,AncestryChanged=true,InputBegan=true,InputEnded=true,InputChanged=true,MouseButton1Click=true,Activated=true,MouseEnter=true,MouseLeave=true,FocusLost=true,Focused=true,Changed=true,WindowFocusReleased=true,RenderStepped=true,Heartbeat=true,PlayerAdded=true,Completed=true}
    local methods,meta={},{}
    local allInstances = {}
    function methods:GetChildren() return table.clone(self._children) end
    function methods:GetDescendants()
        local result={};local function visit(parent) for _,child in ipairs(parent._children) do result[#result+1]=child;visit(child) end end
        visit(self);return result
    end
    function methods:FindFirstChild(name,recursive) for _,child in ipairs(recursive and self:GetDescendants() or self._children) do if child.Name==name then return child end end end
    function methods:WaitForChild(name) return self:FindFirstChild(name) end
    function methods:FindFirstChildOfClass(class) for _,child in ipairs(self._children) do if child:IsA(class) then return child end end end
    function methods:FindFirstAncestorWhichIsA(class) local p=self.Parent;while p do if p:IsA(class) then return p end;p=p.Parent end end
    methods.FindFirstAncestorOfClass=methods.FindFirstAncestorWhichIsA
    function methods:IsA(class)
        if class=='GuiButton' then return self.ClassName=='TextButton' or self.ClassName=='ImageButton' end
        if class=='GuiObject' then return ({Frame=true,ScrollingFrame=true,TextButton=true,ImageButton=true,TextLabel=true,ImageLabel=true,TextBox=true})[self.ClassName] or false end
        return self.ClassName==class or class=='Instance'
    end
    function methods:GetPropertyChangedSignal(key) self._events[key]=self._events[key] or signal();return self._events[key] end
    function methods:Destroy()
        if self._destroyed then return end
        self._destroyed=true
        if self._events.Destroying then self._events.Destroying:Fire() end
        for _,child in ipairs(self:GetChildren()) do child:Destroy() end
        self.Parent=nil
        for _,event in pairs(self._events) do for _,listener in ipairs(event.Listeners) do listener[1]:Disconnect() end end
    end
    function methods:ClearAllChildren() for _,child in ipairs(self:GetChildren()) do child:Destroy() end end
    function methods:SetAttribute(key,value) self._attributes[key]=value end
    function methods:GetAttribute(key) return self._attributes[key] end
    function methods:CaptureFocus() self._focused=true end
    function methods:ReleaseFocus() self._focused=false end
    function methods:GetFullName() return self.Name end
    function methods:IsDescendantOf(ancestor) local parent=self.Parent;while parent do if parent==ancestor then return true end;parent=parent.Parent end;return false end
    meta.__index=function(o,key)
        if methods[key] then return methods[key] end
        if eventNames[key] then o._events[key]=o._events[key] or signal();return o._events[key] end
        local value=o._properties[key];if value~=nil then return value end
        if key=='AbsoluteSize' then return env.Vector2.new(400,40) end
        if key=='AbsolutePosition' or key=='AbsoluteContentSize' or key=='CanvasPosition' or key=='TextBounds' then return env.Vector2.zero end
        if key=='Visible' or key=='Active' or key=='Selectable' or key=='Interactable' or key=='TextEditable' or key=='Enabled' then return true end
        if key=='Text' then return '' end
        if key=='Rotation' or key=='BackgroundTransparency' then return 0 end
        if key=='Size' or key=='Position' then return env.UDim2.new() end
        if key=='Scale' then return 1 end
        return methods.FindFirstChild(o,key)
    end
    meta.__newindex=function(o,key,value)
        local previous=o._properties[key]
        if key=='Parent' then
            if previous then local index=table.find(previous._children,o);if index then table.remove(previous._children,index) end end
            if value then value._children[#value._children+1]=o end
        end
        o._properties[key]=value
        if previous~=value and o._events[key] then o._events[key]:Fire() end
    end
    env.Instance={new=function(class,parent)
        local o=setmetatable({_properties={ClassName=class,Name=class},_children={},_events={},_attributes={}},meta)
        allInstances[#allInstances + 1] = o; o._properties.PreviewId = tostring(#allInstances)
        o.Parent=parent;return o
    end}
    env.typeof=function(value) if getmetatable(value)==meta then return 'Instance' end;return typeof(value) end
    env.TweenInfo={new=function(...) return {...} end}
    local services={}
    for _,name in ipairs({'CoreGui','Players','UserInputService','RunService','Workspace','HttpService','GuiService','TextService','Lighting','ReplicatedStorage','ContentProvider','SoundService'}) do services[name]=env.Instance.new(name) end
    services.UserInputService.GetFocusedTextBox=function() return nil end
    services.UserInputService.IsKeyDown=function() return false end
    services.UserInputService.GetMouseLocation=function() return env.Vector2.zero end
    services.GuiService.GetGuiInset=function() return env.Vector2.zero,env.Vector2.zero end
    services.RunService.IsStudio=function() return true end
    services.TextService.GetTextSize=function() return env.Vector2.new(80,14) end
    services.TweenService={Create=function(_,o,_,properties)
        return {Completed=signal(),Play=function() for key,value in pairs(properties) do o[key]=value end end,Cancel=function() end}
    end}
    local player=env.Instance.new('Player');env.Instance.new('PlayerGui',player)
    player.UserId=123;player.Name='TestPlayer';player.DisplayName='Test Player'
    services.Players.LocalPlayer=player;services.Players.GetPlayers=function() return {player} end
    services.Players.GetUserThumbnailAsync=function() return 'rbxassetid://0',true end
    services.Workspace.CurrentCamera=env.Instance.new('Camera');services.Workspace.CurrentCamera.ViewportSize=env.Vector2.new(1280,720)
    services.HttpService.JSONEncode=function(_,data) return serde.encode('json',data) end
    services.HttpService.JSONDecode=function(_,data) return serde.decode('json',data) end
    services.HttpService.GenerateGUID=function() return 'test-guid' end
    env.game={PlaceId=1,GameId=2,GetService=function(_,name) return assert(services[name],name) end};env.workspace=services.Workspace
    env._G={};env.getgenv=function() return env._G end
    local files,writes={},{}
    if options.filesystem~=false then
        env.writefile=function(path,content) if options.failWrite then error('disk unavailable') end;files[path]=content;writes[path]=(writes[path] or 0)+1 end
        env.readfile=function(path) return assert(files[path],'missing file') end
        env.isfile=function(path) return files[path]~=nil end
        env.makefolder=function(path) files[path]=true end;env.isfolder=function(path) return files[path]==true end
        env.delfile=function(path) files[path]=nil end
        env.listfiles=function(folder) local result={};for path,value in pairs(files) do if type(value)=='string' and path:sub(1,#folder+1)==folder..'/' then result[#result+1]=path end end;return result end
    end
    local root=env.Instance.new('ModuleScript');root.Name='SweetUI'
    local modules={}
    for _,folder in ipairs({'Core','Components','Hub'}) do
        local directory=env.Instance.new('Folder',root);directory.Name=folder
        for _,file in ipairs(fs.readDir('src/'..folder)) do
            if file:sub(-4)=='.lua' then local node=env.Instance.new('ModuleScript',directory);node.Name=file:sub(1,-5);modules[node]='src/'..folder..'/'..file end
        end
    end
    modules[root]='src/init.lua'
    local loaded={}
    function env.require(node)
        if loaded[node]~=nil then return loaded[node] end
        local path=assert(modules[node],'Unknown module: '..tostring(node))
        local moduleEnv=table.clone(env);moduleEnv.script=node
        local result=luau.load(fs.readFile(path),{debugName=path,environment=moduleEnv})();loaded[node]=result;return result
    end
    local rt={Env=env,Services=services,Files=files,Writes=writes,Root=root,Instances=allInstances}
    function rt:Module(name) return env.require(assert(root:FindFirstChild(name,true),name)) end
    function rt:Library(bundle)
        if bundle then return luau.load(fs.readFile('dist/SweetUI.lua'),{debugName='SweetUI.bundle',environment=env})() end
        return env.require(root)
    end
    function rt:Run(source, name)
        return luau.load(source,{debugName=name or "test",environment=env})()
    end
    function rt:CountInputListeners()
        local count=0;for _,event in pairs(services.UserInputService._events) do for _,listener in ipairs(event.Listeners) do if listener[1].Connected then count+=1 end end end;return count
    end
    return rt
end
return Runtime
