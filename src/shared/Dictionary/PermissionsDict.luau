local Permissions = {}

Permissions.Admins = {
	"Ruxton07",
}

for t in Permissions do
    if typeof(t) == "table" then
        table.freeze(t)
    end
end
table.freeze(Permissions)

return Permissions