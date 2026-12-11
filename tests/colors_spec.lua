local T = require("helpers")

T.case("large title colors", function()
  local colors = require("org-present.colors")
  vim.api.nvim_set_hl(0, "OrgPresentTitle", { fg = 0x000000, bg = 0xff79c6 })
  colors.apply({})
  T.eq(
    "present: a large title takes the band's color",
    vim.api.nvim_get_hl(0, { name = "OrgPresentBigTitle" }).fg,
    0xff79c6
  )
  colors.apply({ big_title = { fg = 0x50fa7b } })
  T.eq(
    "present: unless set itself",
    vim.api.nvim_get_hl(0, { name = "OrgPresentBigTitle" }).fg,
    0x50fa7b
  )
end)

T.case("present colors from the theme", function()
  local colors = require("org-present.colors")
  T.eq("present: mixing halfway", colors.mix(0x000000, 0xffffff, 0.5), 0x808080)
  T.eq("present: a short group name", colors.group("quote_text"), "OrgPresentQuoteText")
  T.eq("present: a full group name stays", colors.group("OrgPresentTitle"), "OrgPresentTitle")
  local function luma(c)
    return math.floor(c / 65536) % 256 + math.floor(c / 256) % 256 + c % 256
  end
  for _, theme in ipairs({ { "dark", 0x14161b }, { "light", 0xffffff } }) do
    T.stub(vim.o, "background", theme[1])
    T.stub(vim.api, "nvim_get_hl", function(_, opts)
      return opts.name == "Normal" and { fg = 0x808080, bg = theme[2] } or {}
    end)
    local palette = colors.palette()
    T.eq(
      "present: on a "
        .. theme[1]
        .. " theme the panel is darker than the slide, the shadow darker still",
      luma(theme[2]) > luma(palette.OrgPresentCode.bg)
        and luma(palette.OrgPresentCode.bg) > luma(palette.OrgPresentShadow.fg),
      true
    )
    T.eq(
      "present: and the title band takes the slide's background as text",
      palette.OrgPresentTitle.fg,
      theme[2]
    )
  end
end)
