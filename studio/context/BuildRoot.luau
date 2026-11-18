--!strict
-- The DalbitBuild folder the Edit-time context constructors build with (Kit and Build's modules), by the fixed sibling
-- path: the DalbitBuild beside this DalbitContext (in ServerStorage the live one; in a folder holding clones of both,
-- such as Build5o.fresh()'s, the fresh clone).
--
-- Contract:
--   require(BuildRoot) -> that DalbitBuild folder. One require gives both the folder and the handle types: a context
--   module requires Kit and Build's modules through the folder and casts each to its handle (docs/ops/architecture.md
--   P5):
--     local BuildRoot = require(script.Parent.BuildRoot)
--     local Kit = require(BuildRoot.Kit) :: BuildRoot.Kit
--     local Fitout = require(BuildRoot.Build.Fitout) :: BuildRoot.Fitout
--   The handles are types only, declared from the same fixed path, which luau-lsp checks against the Rojo sourcemap and
--   which never runs: Kit, and the Build modules the context constructors use (Core, Walls, Surfaces, Circulation,
--   Hall, Fitout, Furniture, Props).
-- Mirror of studio/context/BuildRoot.luau in the project folder (ServerStorage.DalbitContext.BuildRoot).

export type Kit = typeof(require(script.Parent.Parent.DalbitBuild.Kit))
export type Core = typeof(require(script.Parent.Parent.DalbitBuild.Build.Core))
export type Walls = typeof(require(script.Parent.Parent.DalbitBuild.Build.Walls))
export type Surfaces = typeof(require(script.Parent.Parent.DalbitBuild.Build.Surfaces))
export type Circulation = typeof(require(script.Parent.Parent.DalbitBuild.Build.Circulation))
export type Hall = typeof(require(script.Parent.Parent.DalbitBuild.Build.Hall))
export type Fitout = typeof(require(script.Parent.Parent.DalbitBuild.Build.Fitout))
export type Furniture = typeof(require(script.Parent.Parent.DalbitBuild.Build.Furniture))
export type Props = typeof(require(script.Parent.Parent.DalbitBuild.Build.Props))

return script.Parent.Parent.DalbitBuild
