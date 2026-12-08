;;; my-forge-bot.el --- Install the forge-bot Emacs client -*- lexical-binding: t -*-

;;; Code:

(require 'my-vendor)

(my-vendor-install-git "forgejo.shylockhg.me" "shylock" "forge-bot")

(add-to-list 'load-path
             (expand-file-name "forge-bot.el"
                               (my-vendor-dest "shylock" "forge-bot")))
(require 'forge-bot)

(provide 'my-forge-bot)
;;; my-forge-bot.el ends here
