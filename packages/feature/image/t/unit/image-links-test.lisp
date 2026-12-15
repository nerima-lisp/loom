(in-package #:loom/test)

(describe "image link detection"
  (it "finds the relative target of a Markdown image link"
    (expect (loom/feature/image:line-image-path "![dot](dot.png)" :markdown) :to-equal "dot.png")
    (expect (loom/feature/image:line-image-path "see ![a b](img/dot.png \"title\") here" :markdown)
            :to-equal "img/dot.png")
    (expect (loom/feature/image:line-image-path "![x](<../up.png>)" :markdown) :to-equal "../up.png")
    (expect (loom/feature/image:line-image-path "![](photo.jpg)" :markdown) :to-equal "photo.jpg"))

  (it "skips Markdown targets that are not relative files and takes the next link"
    (expect (loom/feature/image:line-image-path "![a](https://example.com/a.png)" :markdown) :to-be nil)
    (expect (loom/feature/image:line-image-path "![a](/etc/a.png)" :markdown) :to-be nil)
    (expect (loom/feature/image:line-image-path "![a](~/a.png)" :markdown) :to-be nil)
    (expect (loom/feature/image:line-image-path "![a](data:image/png;base64,AAAA)" :markdown) :to-be nil)
    (expect (loom/feature/image:line-image-path "![a](http://x/a.png) ![b](b.png)" :markdown)
            :to-equal "b.png")
    (expect (loom/feature/image:line-image-path "[a](a.png)" :markdown) :to-be nil)
    (expect (loom/feature/image:line-image-path "![a](unclosed.png" :markdown) :to-be nil))

  (it "finds the relative image target of an Org file link"
    (expect (loom/feature/image:line-image-path "[[file:dot.png]]" :org) :to-equal "dot.png")
    (expect (loom/feature/image:line-image-path "[[file:img/dot.PNG][caption]]" :org) :to-equal "img/dot.PNG")
    (expect (loom/feature/image:line-image-path "[[file:dot.png::12]]" :org) :to-equal "dot.png"))

  (it "ignores Org links that are not image files"
    (expect (loom/feature/image:line-image-path "[[file:notes.org]]" :org) :to-be nil)
    (expect (loom/feature/image:line-image-path "[[file:/abs/dot.png]]" :org) :to-be nil)
    (expect (loom/feature/image:line-image-path "[[https://example.com/a.png]]" :org) :to-be nil)
    (expect (loom/feature/image:line-image-path "[[file:dot.png" :org) :to-be nil))

  (it "reads Markdown links only in Markdown and Org links only in Org"
    (expect (loom/feature/image:line-image-path "![dot](dot.png)" :org) :to-be nil)
    (expect (loom/feature/image:line-image-path "[[file:dot.png]]" :markdown) :to-be nil)
    (expect (loom/feature/image:line-image-path "![dot](dot.png)" :text) :to-be nil)))
