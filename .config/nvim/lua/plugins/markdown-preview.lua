return {
  "iamcco/markdown-preview.nvim",
  init = function()
    -- bundled binary fails to launch the browser, so open the url with xdg-open ourselves
    vim.cmd([[
      function! MkdpOpen(url)
        call jobstart(['xdg-open', a:url], {'detach': v:true})
      endfunction
    ]])
    vim.g.mkdp_browserfunc = "MkdpOpen"
  end,
}
