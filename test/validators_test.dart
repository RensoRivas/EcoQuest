import 'package:ecoquest/core/validators.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('El registro requiere nombre y contraseña con mayúscula y número', () {
    expect(Validators.fullName('   '), isNotNull);
    expect(Validators.fullName('Ana María Quispe'), isNull);
    expect(Validators.registerPassword('Clave1'), isNotNull);
    expect(Validators.registerPassword('clave123'), isNotNull);
    expect(Validators.registerPassword('Claveabc'), isNotNull);
    expect(Validators.registerPassword('Árbol123'), isNotNull);
    expect(Validators.registerPassword('Arbol123!'), isNull);
    expect(Validators.registerPassword('ARBOL123!'), isNotNull);
    expect(Validators.registerPassword('Arbol123'), isNotNull);
    expect(Validators.confirmPassword('', 'Clave123!'), isNotNull);
    expect(Validators.confirmPassword('Clave124!', 'Clave123!'), isNotNull);
    expect(Validators.confirmPassword('Clave123!', 'Clave123!'), isNull);
  });
  test('Valida correo requerido, formato y espacios exteriores', () {
    expect(Validators.email(null), isNotNull);
    expect(Validators.email(''), isNotNull);
    expect(Validators.email('correo@'), isNotNull);
    expect(Validators.email('correo con espacios@ejemplo.pe'), isNotNull);
    expect(Validators.email(' persona@ejemplo.pe '), isNull);
  });

  test('Requiere contraseña con al menos ocho caracteres', () {
    expect(Validators.password(null), isNotNull);
    expect(Validators.password('        '), isNotNull);
    expect(Validators.password('1234567'), isNotNull);
    expect(Validators.password('clave123'), isNull);
  });
}
