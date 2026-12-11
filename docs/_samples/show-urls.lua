--- Follow every link with the address it points at, so a picture of the
--- document shows where each link goes.
function Link(el)
  return { el, pandoc.Str(' ('), pandoc.Code(el.target), pandoc.Str(')') }
end
