import 'package:flutter/cupertino.dart';
import 'theme.dart';

/// A password box with a button that shows or hides what is typed.
class PasswordField extends StatefulWidget {
  const PasswordField({super.key, this.controller, this.onChanged, required this.placeholder});
  final TextEditingController? controller;
  final ValueChanged<String>? onChanged;
  final String placeholder;
  @override
  State<PasswordField> createState() => _PasswordFieldState();
}

class _PasswordFieldState extends State<PasswordField> {
  var hidden = true;

  @override
  Widget build(BuildContext context) => CupertinoTextField(
        controller: widget.controller,
        onChanged: widget.onChanged,
        placeholder: widget.placeholder,
        obscureText: hidden,
        autocorrect: false,
        enableSuggestions: false,
        suffix: CupertinoButton(
            padding: const EdgeInsets.symmetric(horizontal: 10),
            onPressed: () => setState(() => hidden = !hidden),
            child: Icon(hidden ? CupertinoIcons.eye : CupertinoIcons.eye_slash,
                size: 20,
                semanticLabel: hidden
                    ? t(context, 'Show password', 'إظهار كلمة المرور')
                    : t(context, 'Hide password', 'إخفاء كلمة المرور'))),
      );
}
