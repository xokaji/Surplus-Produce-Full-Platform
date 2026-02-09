class DemandPredictor:

    def predict(self, data):
        # Placeholder logic (rule-based)
        if data.days_to_expiry <= 2:
            return "High", 0.85
        return "Medium", 0.65
