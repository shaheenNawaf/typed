import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:typed/utils/task_icon.dart';

void main() {
  test('icons come from the task\'s own words', () {
    expect(taskIcon('Pay Meralco'), Icons.bolt_rounded);
    expect(taskIcon('Buy eggs'), Icons.egg_outlined);
    expect(taskIcon('Call the dentist'), Icons.medical_services_outlined);
    expect(taskIcon('Pick up Mia from ballet'), Icons.directions_car_outlined);
    expect(taskIcon('Tawagan si Mama'), Icons.call_outlined);
    expect(taskIcon('Bayaran yung upa'), Icons.home_outlined);
  });

  test('whole words only, plurals allowed', () {
    expect(taskIcon('Return library cards'), isNot(Icons.directions_car_outlined));
    expect(taskIcon('Get ready'), Icons.task_alt_rounded);
    expect(taskIcon('Answer emails'), Icons.mail_outline_rounded);
  });
}
