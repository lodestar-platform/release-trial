{{- /*
app-lib.file gives the text of a file of the library: include "app-lib.file" (dict "root" $ "path" "files/x").
.Files is the project's chart, not the library, and answers a missing file with an empty text. So the render ends here
with the file's name; an empty file ends it too.
*/ -}}
{{- define "app-lib.file" -}}
{{- $text := .root.Files.Get .path -}}
{{- if not $text }}{{ fail (printf "app-lib: no file %s in the library, or it is empty" .path) }}{{ end -}}
{{- $text -}}
{{- end -}}
