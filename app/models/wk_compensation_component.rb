class WkCompensationComponent < ApplicationRecord
  KINDS = %w[earning deduction employer].freeze
  CALCULATIONS = %w[fixed percent formula].freeze
  ROUNDINGS = %w[none up down nearest].freeze

  has_many :structure_lines, :class_name => 'WkCompensationStructureLine', :foreign_key => 'component_id', :dependent => :destroy

  validates_presence_of :code, :name
  validates_inclusion_of :kind, :in => KINDS
  validates_inclusion_of :calculation, :in => CALCULATIONS
  validates_inclusion_of :rounding, :in => ROUNDINGS, :allow_blank => true
  scope :ordered, -> { order(:sort_order, :code) }

  # Components loaded from an example set carry '(example)' in their name.
  def example?
    name.to_s.include?('(example)')
  end

  # Amount of this component for a base salary.
  #   fixed    - default_amount
  #   percent  - percent of percent_of (base, gross or an earlier component code)
  #   formula  - the formula expression, 'base' allowed as the only variable
  # When input_code and rate are both set the amount is rate times that input;
  # prorate scales by the employee FTE; rounding finishes the amount.
  def amount_for(base_amount, inputs = {}, gross_before = nil, fte = 1.0)
    base = base_amount.to_f
    value =
      if input_code.present? && rate.present?
        rate.to_f * inputs[input_code.to_s].to_f
      else
        case calculation
        when 'fixed' then default_amount.nil? ? nil : default_amount.to_f
        when 'percent' then percent_base(base, gross_before, inputs) * percent.to_f / 100.0
        when 'formula' then evaluate_formula(formula, base)
        end
      end
    return nil if value.nil?
    value = value * fte.to_f if prorate
    round_amount(value)
  end

  def percent_base(base, gross_before, inputs)
    key = percent_of.to_s.strip.downcase
    return gross_before.to_f if key == 'gross' && !gross_before.nil?
    return inputs[key].to_f if key.present? && inputs.key?(key)
    base
  end

  def round_amount(value)
    digits = rounding_precision.to_i
    digits = 2 if digits <= 0
    case rounding
    when 'up' then value.ceil(digits)
    when 'down' then value.floor(digits)
    when 'nearest' then value.round(digits)
    else value.round(2)
    end.to_f
  end

  # Tiny arithmetic evaluator: numbers, base, + - * / and parentheses.
  # No expression is handed to eval.
  def evaluate_formula(expression, base)
    tokens = tokenize_formula(expression.to_s, base)
    return nil if tokens.empty?
    resolve_formula(tokens)
  end

  def tokenize_formula(text, base)
    tokens = []
    number = ''
    word = ''
    flush = lambda do
      unless number.empty?
        tokens << [:num, number.to_f]
        number = ''
      end
      unless word.empty?
        token = word_token(word, base)
        word = ''
        return false if token.nil?
        tokens << token
      end
      true
    end
    text.each_char do |ch|
      if (ch >= '0' && ch <= '9') || ch == '.'
        number += ch
      elsif (ch >= 'a' && ch <= 'z') || (ch >= 'A' && ch <= 'Z') || ch == '_'
        word += ch
      else
        return [] unless flush.call
        if ['+', '-', '*', '/'].include?(ch)
          tokens << [:op, ch]
        elsif ch == '('
          tokens << [:lparen, ch]
        elsif ch == ')'
          tokens << [:rparen, ch]
        elsif ch != ' '
          return []
        end
      end
    end
    return [] unless flush.call
    tokens
  end

  def word_token(word, base)
    return [:num, base.to_f] if word.downcase == 'base'
    nil
  end

  def resolve_formula(tokens)
    values = []
    operators = []
    precedence = { '+' => 1, '-' => 1, '*' => 2, '/' => 2 }
    tokens.each do |kind, value|
      if kind == :num
        values << value
      elsif kind == :lparen
        operators << :lparen
      elsif kind == :rparen
        while operators.any? && operators.last != :lparen
          return nil unless apply_operator(values, operators.pop)
        end
        return nil if operators.empty?
        operators.pop
      else
        while operators.any? && operators.last != :lparen && precedence[operators.last].to_i >= precedence[value]
          return nil unless apply_operator(values, operators.pop)
        end
        operators << value
      end
    end
    while operators.any?
      op = operators.pop
      return nil if op == :lparen
      return nil unless apply_operator(values, op)
    end
    values.size == 1 ? values.first.to_f : nil
  end

  def apply_operator(values, op)
    return false if values.size < 2
    right = values.pop
    left = values.pop
    result = case op
             when '+' then left + right
             when '-' then left - right
             when '*' then left * right
             when '/' then right.to_f == 0.0 ? nil : left / right.to_f
             end
    return false if result.nil?
    values << result
    true
  end
end
