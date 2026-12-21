///|
const VERSION = "0.4.0"

///|
fn help() -> String {
  (
    #|gb7714 · 离线参考文献表生成器 (GB/T 7714-2015 / 2025)
    #|用法  gb7714 <文件.bib|文件.json|-> [更多文件...] [选项]
    #|  --standard 2015|2025        选择著录标准，默认 2015，影响解析、校验与输出
    #|  --input bibtex|csl          单文件指定格式，多文件中用于 - 和未知后缀
    #|  --order PATH                仅著录清单中的键，每行一个，顺序编码按首次出现编号
    #|  --style numeric|author-year 顺序编码制（默认）或著者-出版年制
    #|  --format text|markdown      纯文本（默认）或 Markdown 列表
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
  let mut output = "-"
  let mut mode = ""
  let mut standard : @gb.StandardVersion = Gb2015
  let mut standard_set = false
  let mut style : @gb.Style = Numeric
  let mut format : @gb.Format = Text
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
          ("--format", "text") => format = Text
          ("--format", "markdown") => format = Markdown
          ("--input", "bibtex" | "csl") => mode = value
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
  if order_file == "-" && inputs.contains("-") {
    return usage("引用清单和文献不能同时读取标准输入")
  }
  let multi = inputs.length() > 1
  let qualify = multi || order_file != ""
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
      if json {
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
  let lib = if order_file == "" {
    @gb.parse_sources(sources, standard~)
  } else {
    let manifest = read_file(order_file)
    if manifest[1] != "" {
      if json {
        json_report([], failure=(order_file, manifest[1]))
      } else {
        stderr("读取失败 \{order_file}: " + manifest[1])
      }
      return 1
    }
    // Protect the order file against overwrites, including hard link aliases.
    inputs.push(order_file)
    @gb.parse_sources(
      sources,
      standard~,
      order=manifest[0],
      order_name=order_file,
    )
  }
  let errors = lib.has_errors()
  if !json && (report || errors || strict) {
    for d in lib.diagnostics {
      let prefix = if qualify { "" } else { inputs[0] + ":" }
      stderr("\{prefix}\{d.source} [\{d.code}] \{d.key} \{d.message}")
    }
  }
  let refused = strict && !lib.diagnostics.is_empty()
  if errors || refused || check_only {
    if json {
      json_report(lib.diagnostics)
    }
    return if errors { 1 } else if refused { 3 } else { 0 }
  }
  let rendered = lib.render(style~, format~)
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
        json_report(lib.diagnostics, failure=(output, err))
      } else {
        stderr("写入失败 \{output}: " + err)
      }
      return 1
    }
  }
  if json {
    json_report(lib.diagnostics)
  }
  0
}

///|
fn main {
  set_status(run(@env.args()))
}
