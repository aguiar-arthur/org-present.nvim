local T = require("helpers")
local images = require("org-present.machine.images")

T.case("why pictures cannot be shown", function()
  local state = images.snacks_state
  local function snacks(supports)
    return { image = { supports_terminal = supports } }
  end
  T.eq("no snacks.nvim", state(nil), "missing")
  T.eq("one with no image module", state({}), "no_image")
  T.eq("an image module that cannot tell the terminal", state({ image = {} }), "no_image")
  T.eq(
    "a terminal that does not speak the protocol",
    state(snacks(function()
      return false
    end)),
    "no_terminal"
  )
  T.eq(
    "and one that does",
    state(snacks(function()
      return true
    end)),
    "ok"
  )
end)

T.case("whether pictures can be shown", function()
  T.stub(package.loaded, "snacks", nil)
  T.stub(package.preload, "snacks", nil)
  T.eq("no snacks.nvim, no pictures", images.ready(), false)
  T.stub(package.loaded, "snacks", { image = {} })
  T.eq("a snacks.nvim that cannot tell the terminal, no pictures", images.ready(), false)
  T.stub(package.loaded, "snacks", {
    image = {
      supports_terminal = function()
        return false
      end,
    },
  })
  T.eq("a terminal that cannot show them, no pictures", images.ready(), false)
  if vim.fn.executable("magick") == 1 then
    T.stub(package.loaded, "snacks", {
      image = {
        supports_terminal = function()
          return true
        end,
      },
    })
    T.eq("with ImageMagick and a terminal that shows them, pictures", images.ready(), true)
  end
end)

T.case("a terminal cell", function()
  T.stub(package.loaded, "snacks", {
    image = {
      terminal = {
        size = function()
          return { cell_width = 9, cell_height = 18, scale = 2 }
        end,
      },
    },
  })
  T.eq("is as snacks.nvim measures it", images.cell(), { width = 9, height = 18, scale = 2 })
  T.stub(package.loaded, "snacks", {
    image = {
      terminal = {
        size = function()
          return { cell_width = 9, cell_height = 18 }
        end,
      },
    },
  })
  T.eq("and its scale is 1 when it says none", images.cell().scale, 1)
end)
