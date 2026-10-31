-- The DalbitBuild folder the Edit-time constructors build with (Kit and Build's modules): the DalbitBuild beside this
-- DalbitContext (in ServerStorage the live one; in a folder holding clones of both, such as Build5o.fresh()'s, the
-- fresh clone), else ServerStorage.DalbitBuild.
-- Mirror of studio/context/BuildRoot.luau in the project folder (ServerStorage.DalbitContext.BuildRoot).
local up = script.Parent.Parent
return up and up:FindFirstChild("DalbitBuild") or game:GetService("ServerStorage").DalbitBuild
