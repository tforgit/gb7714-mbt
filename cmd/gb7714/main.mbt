///|
const VERSION = "0.5.0"

///|
fn help() -> String {
  (
    #|gb7714 · 离线参考文献表生成器 (GB/T 7714-2015 / 2025)
    #|用法  gb7714 <文件.bib|文件.json|-> [更多文件...] [选项]
    #|  --compare                   比较 2015 和 2025 的书目、排序及诊断，可用 --format json
    #|  --standard 2015|2025        选择著录标准，默认 2015，影响解析、校验与输出
    #|  --input bibtex|csl          单文件指定格式，多文件中用于 - 和未知后缀
    #|  --aux PATH                  按 LaTeX 辅助文件选取文献，先主文件，再显式提供各子文件
    #|  --refsection N              选择 biblatex 独立文献分区（配合 --aux）
    #|  --refsection all            配合 --aux --format biblatex -o 新目录批量导出各分区
    #|  --order PATH                仅著录清单中的键，每行一个，顺序编码按首次出现编号
    #|  --style numeric|author-year 顺序编码制（默认）或著者-出版年制
    #|  --format text|markdown|bbl  纯文本（默认）、Markdown 或 LaTeX 顺序编码书目
    #|  --format biblatex           供 Biber 读取的 .bib，支持顺序编码与著者年
    #|  -o, --output PATH           写入文件，默认输出到 stdout
    #|  --report                    在 stderr 输出诊断
    #|  --report-json               在 stderr 输出 JSON 诊断数组
    #|  --check                     仅严格检查，不生成正文，不可指定 -o
    #|  --strict                    遇到任何诊断均停止输出，返回 3（语法错误返回 1）
    #|  -h, --help                  查看帮助
    #|  --version                   查看版本
    #|示例  gb7714 examples/mixed.bib --style author-year --report
  )
}

///|
fn usage(message : String) -> Int32 {
  stderr("gb7714: " + message + "。请用 --help 查看用法")
  2
}

///|
/// Emit one JSON document even if the final file operation fails.
fn json_report(
  diagnostics : Array[@gb.Diagnostic],
  failure? : (String, String),
) -> Unit {
  let messages = diagnostics.map(d => Json(d))
  if failure is Some((path, reason)) {
    let error : Json = {
      "source": path,
      "key": "",
      "code": "io",
      "message": reason,
    }
    messages.push(error)
  }
  stderr(Json(messages).stringify())
}

///|
fn run(args : Array[String]) -> Int32 {
  let inputs : Array[String] = []
  let mut order_file = ""
  let aux_files : Array[String] = []
  let mut output = "-"
  let mut mode = ""
  let mut standard : @gb.StandardVersion = Gb2015
  let mut standard_set = false
  let mut style : @gb.Style = Numeric
  let mut format : @gb.Format = Text
  let mut compare = false
  let mut compare_json = false
  let mut tex_format = ""
  let mut refsection : Int32? = None
  let mut batch = false
  let mut report = false
  let mut json = false
  let mut strict = false
  let mut check_only = false
  let mut output_set = false
  let mut i = 2
  while i < args.length() {
    let arg = args[i]
    i += 1
    match arg {
      "--help" | "-h" => {
        println(help())
        return 0
      }
      "--version" => {
        println("gb7714 " + VERSION)
        return 0
      }
      "--compare" => compare = true
      "--report" => report = true
      "--report-json" => json = true
      "--strict" => strict = true
      "--check" => {
        check_only = true
        strict = true
      }
      "--standard"
      | "--style"
      | "--format"
      | "--refsection"
      | "--aux"
      | "--order"
      | "--input"
      | "--output"
      | "-o" => {
        if i >= args.length() ||
          args[i] == "" ||
          (args[i].has_prefix("-") && args[i] != "-") {
          return usage(arg + " 缺少参数")
        }
        let value = args[i]
        i += 1
        match (arg, value) {
          ("--standard", "2015" | "2025") => {
            if standard_set {
              return usage("只能指定一个著录标准")
            }
            standard_set = true
            standard = if value == "2025" { Gb2025 } else { Gb2015 }
          }
          ("--style", "numeric") => style = Numeric
          ("--style", "author-year") => style = AuthorYear
          ("--refsection", _) => {
            if batch || refsection is Some(_) {
              return usage("--refsection 只能指定一次")
            }
            if value == "all" {
              batch = true
              continue
            }
            if !value.iter().all(c => c.is_ascii_digit()) {
              return usage("--refsection 需要非负整数或 all")
            }
            let id = @string.parse_int(value, radix=10) catch {
              _ => return usage("--refsection 超出整数范围")
            }
            refsection = Some(id)
          }
          ("--format", "text" | "markdown" | "json" | "bbl" | "biblatex") => {
            tex_format = if value == "bbl" || value == "biblatex" {
              value
            } else {
              ""
            }
            compare_json = value == "json"
            format = if value == "markdown" { Markdown } else { Text }
          }
          ("--input", "bibtex" | "csl") => mode = value
          ("--aux", _) => {
            if value == "-" && aux_files.contains("-") {
              return usage("辅助文件只能读取一次标准输入")
            }
            aux_files.push(value)
          }
          ("--order", _) => {
            if order_file != "" {
              return usage("只能指定一份引用清单")
            }
            order_file = value
          }
          ("-o" | "--output", _) => {
            if output_set {
              return usage("只能指定一个输出文件")
            }
            output_set = true
            output = value
          }
          _ => return usage("不支持的参数 " + arg + " " + value)
        }
      }
      _ => {
        if arg != "-" && arg.has_prefix("-") {
          return usage("未知选项 " + arg)
        }
        if arg == "" {
          return usage("输入路径为空")
        }
        if arg == "-" && inputs.contains("-") {
          return usage("标准输入只能读取一次")
        }
        inputs.push(arg)
      }
    }
  }
  if compare && (standard_set || report || json || strict) {
    return usage(
      "--compare 已包含两版诊断，不可与 --standard、--check、--strict 或报告选项并用",
    )
  }
  if batch && (tex_format != "biblatex" || (!check_only && output == "-")) {
    return usage(
      "--refsection all 需要 --format biblatex 及 -o 新目录或 --check",
    )
  }
  if (batch || refsection is Some(_)) && aux_files.is_empty() {
    return usage("--refsection 需要 --aux")
  }
  if tex_format != "" && compare {
    return usage("--format bbl 或 biblatex 不可与 --compare 并用")
  }
  if tex_format == "bbl" && style != Numeric {
    return usage(
      "--format bbl 仅支持顺序编码，著者年请使用 --format biblatex",
    )
  }
  if compare_json && !compare {
    return usage("--format json 仅用于 --compare")
  }
  if inputs.is_empty() {
    return usage("请指定输入文件")
  }
  if check_only && output_set {
    return usage("--check 不可指定输出文件")
  }
  if report && json {
    return usage("两种诊断格式只能选择一种")
  }
  // Validate the full argument list before consuming stdin.
  if order_file != "" && !aux_files.is_empty() {
    return usage("--aux 与 --order 不能同时使用")
  }
  if (order_file == "-" || aux_files.contains("-")) && inputs.contains("-") {
    return usage("引用清单和文献不能同时读取标准输入")
  }
  let multi = inputs.length() > 1
  let qualify = compare || multi || order_file != "" || !aux_files.is_empty()
  let kinds : Array[@gb.InputKind] = []
  for input in inputs {
    let path = input.to_lower()
    if (multi || mode == "") && path.has_suffix(".bib") {
      kinds.push(BibTeX)
    } else if (multi || mode == "") && path.has_suffix(".json") {
      kinds.push(Csl)
    } else if mode != "" {
      kinds.push(if mode == "bibtex" { BibTeX } else { Csl })
    } else {
      return usage(
        "请用 --input bibtex 或 --input csl 指定格式 " + input,
      )
    }
  }
  let sources : Array[@gb.Source] = []
  for idx, input in inputs {
    let result = read_file(input)
    if result[1] != "" {
      if json || compare_json {
        json_report([], failure=(input, result[1]))
      } else {
        stderr("读取失败 \{input}: " + result[1])
      }
      return 1
    }
    sources.push({
      name: if qualify {
        input
      } else {
        ""
      },
      kind: kinds[idx],
      text: result[0],
    })
  }
  let order : String? = if order_file == "" {
    None
  } else {
    let manifest = read_file(order_file)
    if manifest[1] != "" {
      if json || compare_json {
        json_report([], failure=(order_file, manifest[1]))
      } else {
        stderr("读取失败 \{order_file}: " + manifest[1])
      }
      return 1
    }
    // Protect the order file against overwrites, including hard link aliases.
    inputs.push(order_file)
    Some(manifest[0])
  }
  let aux : Array[@gb.AuxFile] = []
  for file in aux_files {
    let contents = read_file(file)
    if contents[1] != "" {
      if json || compare_json {
        json_report([], failure=(file, contents[1]))
      } else {
        stderr("读取失败 " + file + ": " + contents[1])
      }
      return 1
    }
    aux.push({ name: aux_name(aux_files[0], file), text: contents[0], })
    inputs.push(file)
  }
  if batch {
    return export_sections(
      sources, aux, standard, style, output, check_only, strict, report, json,
    )
  }
  if compare {
    let diff = @gb.compare_standards(
      sources,
      style~,
      order?,
      aux~,
      refsection?,
      order_name=order_file,
    )
    let rendered = if compare_json {
      Json(diff).stringify()
    } else {
      diff.render(format~)
    }
    if diff.has_errors() {
      stderr(rendered)
      return 1
    }
    return deliver(inputs, output, rendered, [], compare_json, false)
  }
  let lib = @gb.parse_sources(
    sources,
    standard~,
    order?,
    aux~,
    refsection?,
    order_name=order_file,
  )
  // Check TeX-specific invariants before opening any destination, including
  // for --check. Parsing diagnostics are already present in the library.
  let tex_output = if tex_format != "" && !lib.has_errors() {
    let rendered = if tex_format == "bbl" {
      lib.render_bbl()
    } else {
      lib.render_biblatex(style~)
    }
    match rendered {
      Ok(text) => text
      Err(d) => {
        lib.diagnostics.push(d)
        ""
      }
    }
  } else {
    ""
  }
  let prefix = if qualify { "" } else { inputs[0] + ":" }
  if check_diagnostics(
      lib.diagnostics,
      prefix,
      check_only,
      strict,
      report,
      json,
    )
    is Some(code) {
    return code
  }
  deliver(
    inputs,
    output,
    if tex_format != "" {
      tex_output
    } else {
      lib.render(style~, format~)
    },
    lib.diagnostics,
    json,
    json,
  )
}

///|
fn deliver(
  inputs : Array[String],
  output : String,
  rendered : String,
  diagnostics : Array[@gb.Diagnostic],
  json : Bool,
  report_success : Bool,
) -> Int32 {
  if output == "-" {
    println(rendered)
  } else {
    let err = write_file(
      FixedArray::from_array(inputs),
      output,
      rendered + "\n",
    )
    if err != "" {
      if json {
        json_report(diagnostics, failure=(output, err))
      } else {
        stderr("写入失败 \{output}: " + err)
      }
      return 1
    }
  }
  if report_success {
    json_report(diagnostics)
  }
  0
}

///|
fn main {
  set_status(run(@env.args()))
}

///|
fn check_diagnostics(
  diagnostics : Array[@gb.Diagnostic],
  prefix : String,
  check_only : Bool,
  strict : Bool,
  report : Bool,
  json : Bool,
) -> Int32? {
  let errors = diagnostics.any(d => d.is_error())
  if !json && (report || errors || strict) {
    for d in diagnostics {
      stderr("\{prefix}\{d.source} [\{d.code}] \{d.key} \{d.message}")
    }
  }
  let refused = strict && !diagnostics.is_empty()
  if errors || refused || check_only {
    if json {
      json_report(diagnostics)
    }
    return Some(if errors { 1 } else if refused { 3 } else { 0 })
  }
  None
}

///|
/// Validate and render every resource before touching the filesystem.
fn export_sections(
  sources : Array[@gb.Source],
  aux : Array[@gb.AuxFile],
  standard : @gb.StandardVersion,
  style : @gb.Style,
  output : String,
  check_only : Bool,
  strict : Bool,
  report : Bool,
  json : Bool,
) -> Int32 {
  let names = ["index.json"]
  let files = [""]
  let manifest : Array[Json] = []
  let diagnostics = []
  match @gb.parse_refsections(sources, standard~, aux~) {
    Err(ds) => diagnostics.append(ds)
    Ok(sections) =>
      for section in sections {
        let id = section.id
        let lib = section.library
        for d in lib.diagnostics {
          diagnostics.push(d.in_section(id))
        }
        match lib.render_biblatex(style~) {
          Err(d) => diagnostics.push(d.in_section(id))
          Ok(body) => {
            let file = "section-\{id}.bib"
            names.push(file)
            files.push(body + "\n")
            manifest.push({
              "id": id,
              "file": file,
              "keys": lib.entries.map(e => e.key),
            })
          }
        }
      }
  }
  if check_diagnostics(diagnostics, "", check_only, strict, report, json)
    is Some(code) {
    return code
  }
  let edition = if standard == Gb2025 { "2025" } else { "2015" }
  let mode = if style == Numeric { "numeric" } else { "author-year" }
  let index : Json = {
    "standard": edition,
    "style": mode,
    "sections": manifest,
  }
  files[0] = index.stringify() + "\n"
  let message = write_sections(
    output,
    FixedArray::from_array(names),
    FixedArray::from_array(files),
  )
  if message != "" {
    if json {
      json_report(diagnostics, failure=(output, message))
    } else {
      stderr("写入失败 \{output}: " + message)
    }
    return 1
  }
  if json {
    json_report(diagnostics)
  }
  0
}
