module statestudio::Syntax

layout Layout = Space* !>> [\ \t\n\r] !>> "//";

lexical Space
  = [\ \t\n\r]
  | @category="Comment" "//" ![\n]* $
  ;

keyword Reserved
  = "machine" | "var" | "event" | "initial" | "final" | "state" | "on" | "when" | "do"
  | "always" | "in" | "true" | "false"
  ;

lexical Id = ([a-zA-Z_] !<< [a-zA-Z_][a-zA-Z0-9_]* !>> [a-zA-Z0-9_]) \ Reserved;
lexical Int = [0-9]+ !>> [0-9];

start syntax Program = "machine" Id name Decl* decls;

syntax Decl
  = "var" Id name "=" Expr init
  | "event" {Id ","}+ names
  | Kind kind "state" Id name "{" Transition* transitions "}"
  | "always" Expr condition
  ;

syntax Kind = "initial" | "final" | ;

syntax Transition = "on" Id event Guard? guard "-\>" Id target Effect? effect;
syntax Guard = "when" Expr condition;
syntax Effect = "do" {Assign ","}+ assigns;
syntax Assign = Id name ":=" Expr val;

syntax Expr
  = Id name
  | Int number
  | "true"
  | "false"
  | "in" Id state
  | bracket "(" Expr ")"
  > "!" Expr
  | "-" Expr
  > left (Expr "*" Expr | Expr "/" Expr | Expr "%" Expr)
  > left (Expr "+" Expr | Expr "-" Expr)
  > non-assoc (Expr "\<" Expr | Expr "\<=" Expr | Expr "\>" Expr | Expr "\>=" Expr | Expr "==" Expr | Expr "!=" Expr)
  > left Expr "&&" Expr
  > left Expr "||" Expr
  > right Expr "==\>" Expr
  ;
