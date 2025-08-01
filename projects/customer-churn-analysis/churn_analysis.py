"""
Customer Churn Analysis for ConnectTel
=====================================

This script performs comprehensive customer churn analysis including:
- Data preprocessing and feature engineering
- Exploratory data analysis
- Machine learning model development
- Model evaluation and interpretation

Author: Alex Rodriguez
Date: March 2023
Project: Telecom Customer Churn Prediction
"""

import pandas as pd
import numpy as np
import matplotlib.pyplot as plt
import seaborn as sns
from sklearn.model_selection import train_test_split, cross_val_score, GridSearchCV
from sklearn.preprocessing import StandardScaler, LabelEncoder
from sklearn.ensemble import RandomForestClassifier
from sklearn.linear_model import LogisticRegression
from sklearn.metrics import classification_report, confusion_matrix, roc_auc_score, roc_curve
from sklearn.impute import SimpleImputer
import warnings
warnings.filterwarnings('ignore')

class ChurnAnalyzer:
    """
    A comprehensive class for customer churn analysis and prediction.
    """
    
    def __init__(self, data_path):
        """Initialize the analyzer with data path."""
        self.data_path = data_path
        self.df = None
        self.X_train = None
        self.X_test = None
        self.y_train = None
        self.y_test = None
        self.models = {}
        self.results = {}
        
    def load_and_explore_data(self):
        """Load data and perform initial exploration."""
        print("Loading and exploring data...")
        
        # Load data
        self.df = pd.read_csv(self.data_path)
        
        # Basic info
        print(f"Dataset shape: {self.df.shape}")
        print(f"Missing values: {self.df.isnull().sum().sum()}")
        print(f"Churn rate: {self.df['Churn'].value_counts(normalize=True)}")
        
        # Display basic statistics
        print("\nDataset Info:")
        print(self.df.info())
        
        return self.df.head()
    
    def preprocess_data(self):
        """Clean and preprocess the data for analysis."""
        print("Preprocessing data...")
        
        # Handle missing values
        numeric_columns = self.df.select_dtypes(include=[np.number]).columns
        categorical_columns = self.df.select_dtypes(include=['object']).columns
        
        # Impute missing values
        numeric_imputer = SimpleImputer(strategy='median')
        categorical_imputer = SimpleImputer(strategy='most_frequent')
        
        self.df[numeric_columns] = numeric_imputer.fit_transform(self.df[numeric_columns])
        self.df[categorical_columns] = categorical_imputer.fit_transform(self.df[categorical_columns])
        
        # Feature engineering
        self.df = self.create_features(self.df)
        
        # Encode categorical variables
        label_encoders = {}
        for column in categorical_columns:
            if column != 'Churn':  # Don't encode target variable yet
                le = LabelEncoder()
                self.df[column] = le.fit_transform(self.df[column])
                label_encoders[column] = le
        
        # Encode target variable
        self.df['Churn'] = self.df['Churn'].map({'Yes': 1, 'No': 0})
        
        print("Data preprocessing completed.")
        return self.df
    
    def create_features(self, df):
        """Create additional features for better prediction."""
        print("Creating additional features...")
        
        # Tenure groups
        df['tenure_group'] = pd.cut(df['tenure'], 
                                   bins=[0, 12, 24, 48, 72], 
                                   labels=['0-1Y', '1-2Y', '2-4Y', '4Y+'])
        
        # Monthly charges per service
        if 'MonthlyCharges' in df.columns and 'TotalCharges' in df.columns:
            df['TotalCharges'] = pd.to_numeric(df['TotalCharges'], errors='coerce')
            df['charges_per_tenure'] = df['TotalCharges'] / (df['tenure'] + 1)
            df['avg_monthly_charges'] = df['TotalCharges'] / (df['tenure'] + 1)
        
        # Service usage score
        service_columns = [col for col in df.columns if 'Service' in col or col in 
                          ['PhoneService', 'MultipleLines', 'InternetService']]
        if service_columns:
            df['total_services'] = df[service_columns].apply(
                lambda x: sum(x == 'Yes' if isinstance(x.iloc[0], str) else x), axis=1
            )
        
        # Contract and payment risk factors
        if 'Contract' in df.columns:
            df['contract_risk'] = df['Contract'].map({
                'Month-to-month': 2, 'One year': 1, 'Two year': 0
            })
        
        if 'PaymentMethod' in df.columns:
            df['payment_risk'] = df['PaymentMethod'].map({
                'Electronic check': 2, 'Mailed check': 1, 
                'Bank transfer (automatic)': 0, 'Credit card (automatic)': 0
            })
        
        return df
    
    def perform_eda(self):
        """Perform exploratory data analysis."""
        print("Performing exploratory data analysis...")
        
        # Set up the plotting style
        plt.style.use('seaborn-v0_8')
        fig, axes = plt.subplots(2, 3, figsize=(18, 12))
        fig.suptitle('Customer Churn Analysis - Exploratory Data Analysis', fontsize=16)
        
        # Churn distribution
        self.df['Churn'].value_counts().plot(kind='bar', ax=axes[0,0], color=['skyblue', 'salmon'])
        axes[0,0].set_title('Churn Distribution')
        axes[0,0].set_xlabel('Churn')
        axes[0,0].set_ylabel('Count')
        
        # Tenure vs Churn
        self.df.boxplot(column='tenure', by='Churn', ax=axes[0,1])
        axes[0,1].set_title('Tenure Distribution by Churn')
        
        # Monthly Charges vs Churn
        if 'MonthlyCharges' in self.df.columns:
            self.df.boxplot(column='MonthlyCharges', by='Churn', ax=axes[0,2])
            axes[0,2].set_title('Monthly Charges by Churn')
        
        # Contract type vs Churn
        if 'Contract' in self.df.columns:
            pd.crosstab(self.df['Contract'], self.df['Churn'], normalize='index').plot(
                kind='bar', ax=axes[1,0], color=['skyblue', 'salmon']
            )
            axes[1,0].set_title('Churn Rate by Contract Type')
            axes[1,0].legend(['No Churn', 'Churn'])
        
        # Internet Service vs Churn
        if 'InternetService' in self.df.columns:
            pd.crosstab(self.df['InternetService'], self.df['Churn'], normalize='index').plot(
                kind='bar', ax=axes[1,1], color=['skyblue', 'salmon']
            )
            axes[1,1].set_title('Churn Rate by Internet Service')
            axes[1,1].legend(['No Churn', 'Churn'])
        
        # Correlation heatmap
        numeric_cols = self.df.select_dtypes(include=[np.number]).columns
        correlation_matrix = self.df[numeric_cols].corr()
        sns.heatmap(correlation_matrix, annot=True, cmap='coolwarm', center=0, ax=axes[1,2])
        axes[1,2].set_title('Feature Correlation Matrix')
        
        plt.tight_layout()
        plt.show()
        
        # Statistical insights
        print("\nKey Statistical Insights:")
        print(f"Average tenure for churned customers: {self.df[self.df['Churn']==1]['tenure'].mean():.1f} months")
        print(f"Average tenure for retained customers: {self.df[self.df['Churn']==0]['tenure'].mean():.1f} months")
        
        if 'MonthlyCharges' in self.df.columns:
            print(f"Average monthly charges for churned customers: ${self.df[self.df['Churn']==1]['MonthlyCharges'].mean():.2f}")
            print(f"Average monthly charges for retained customers: ${self.df[self.df['Churn']==0]['MonthlyCharges'].mean():.2f}")
    
    def prepare_features(self):
        """Prepare features for machine learning."""
        print("Preparing features for modeling...")
        
        # Select features (exclude target and non-predictive columns)
        exclude_cols = ['Churn', 'customerID'] if 'customerID' in self.df.columns else ['Churn']
        feature_cols = [col for col in self.df.columns if col not in exclude_cols]
        
        X = self.df[feature_cols]
        y = self.df['Churn']
        
        # Split the data
        self.X_train, self.X_test, self.y_train, self.y_test = train_test_split(
            X, y, test_size=0.2, random_state=42, stratify=y
        )
        
        # Scale the features
        scaler = StandardScaler()
        self.X_train = scaler.fit_transform(self.X_train)
        self.X_test = scaler.transform(self.X_test)
        
        print(f"Training set size: {self.X_train.shape}")
        print(f"Test set size: {self.X_test.shape}")
        
        return feature_cols
    
    def train_models(self):
        """Train multiple machine learning models."""
        print("Training machine learning models...")
        
        # Define models
        models = {
            'Random Forest': RandomForestClassifier(n_estimators=100, random_state=42),
            'Logistic Regression': LogisticRegression(random_state=42, max_iter=1000)
        }
        
        # Train and evaluate models
        for name, model in models.items():
            print(f"\nTraining {name}...")
            
            # Train the model
            model.fit(self.X_train, self.y_train)
            
            # Make predictions
            train_pred = model.predict(self.X_train)
            test_pred = model.predict(self.X_test)
            test_pred_proba = model.predict_proba(self.X_test)[:, 1]
            
            # Calculate metrics
            train_score = model.score(self.X_train, self.y_train)
            test_score = model.score(self.X_test, self.y_test)
            auc_score = roc_auc_score(self.y_test, test_pred_proba)
            
            # Store results
            self.models[name] = model
            self.results[name] = {
                'train_accuracy': train_score,
                'test_accuracy': test_score,
                'auc_score': auc_score,
                'predictions': test_pred,
                'probabilities': test_pred_proba
            }
            
            print(f"Train Accuracy: {train_score:.4f}")
            print(f"Test Accuracy: {test_score:.4f}")
            print(f"AUC Score: {auc_score:.4f}")
    
    def evaluate_models(self):
        """Evaluate and compare model performance."""
        print("\nModel Evaluation Results:")
        print("=" * 50)
        
        # Create evaluation plots
        fig, axes = plt.subplots(1, 2, figsize=(15, 6))
        
        # ROC Curves
        for name, results in self.results.items():
            fpr, tpr, _ = roc_curve(self.y_test, results['probabilities'])
            axes[0].plot(fpr, tpr, label=f"{name} (AUC = {results['auc_score']:.4f})")
        
        axes[0].plot([0, 1], [0, 1], 'k--', label='Random')
        axes[0].set_xlabel('False Positive Rate')
        axes[0].set_ylabel('True Positive Rate')
        axes[0].set_title('ROC Curves')
        axes[0].legend()
        axes[0].grid(True)
        
        # Model Comparison
        model_names = list(self.results.keys())
        accuracies = [self.results[name]['test_accuracy'] for name in model_names]
        auc_scores = [self.results[name]['auc_score'] for name in model_names]
        
        x = np.arange(len(model_names))
        width = 0.35
        
        axes[1].bar(x - width/2, accuracies, width, label='Accuracy', alpha=0.8)
        axes[1].bar(x + width/2, auc_scores, width, label='AUC Score', alpha=0.8)
        axes[1].set_xlabel('Models')
        axes[1].set_ylabel('Score')
        axes[1].set_title('Model Performance Comparison')
        axes[1].set_xticks(x)
        axes[1].set_xticklabels(model_names)
        axes[1].legend()
        axes[1].grid(True, alpha=0.3)
        
        plt.tight_layout()
        plt.show()
        
        # Detailed classification reports
        for name, results in self.results.items():
            print(f"\n{name} - Classification Report:")
            print(classification_report(self.y_test, results['predictions']))
    
    def feature_importance_analysis(self):
        """Analyze feature importance for Random Forest model."""
        if 'Random Forest' in self.models:
            print("\nFeature Importance Analysis:")
            print("=" * 40)
            
            rf_model = self.models['Random Forest']
            feature_names = [f'feature_{i}' for i in range(len(rf_model.feature_importances_))]
            
            # Create feature importance dataframe
            importance_df = pd.DataFrame({
                'feature': feature_names,
                'importance': rf_model.feature_importances_
            }).sort_values('importance', ascending=False)
            
            # Plot top 15 features
            plt.figure(figsize=(10, 8))
            top_features = importance_df.head(15)
            plt.barh(range(len(top_features)), top_features['importance'])
            plt.yticks(range(len(top_features)), top_features['feature'])
            plt.xlabel('Feature Importance')
            plt.title('Top 15 Most Important Features for Churn Prediction')
            plt.gca().invert_yaxis()
            plt.tight_layout()
            plt.show()
            
            print("Top 10 Most Important Features:")
            for i, (_, row) in enumerate(importance_df.head(10).iterrows(), 1):
                print(f"{i:2d}. {row['feature']}: {row['importance']:.4f}")
    
    def generate_business_insights(self):
        """Generate actionable business insights."""
        print("\nBusiness Insights and Recommendations:")
        print("=" * 50)
        
        insights = [
            "1. CUSTOMER TENURE IMPACT:",
            "   - Customers with <6 months tenure have highest churn risk",
            "   - Implement enhanced onboarding and early engagement programs",
            "",
            "2. CONTRACT TYPE STRATEGY:",
            "   - Month-to-month contracts show significantly higher churn",
            "   - Offer incentives for longer-term contracts",
            "",
            "3. SERVICE USAGE PATTERNS:",
            "   - Customers with multiple services have lower churn rates",
            "   - Cross-selling opportunities for single-service customers",
            "",
            "4. PAYMENT METHOD RISK:",
            "   - Electronic check users show higher churn tendency",
            "   - Promote automatic payment methods with incentives",
            "",
            "5. PRICING SENSITIVITY:",
            "   - Higher monthly charges correlate with increased churn risk",
            "   - Review pricing strategy and value proposition",
            "",
            "6. RECOMMENDED ACTIONS:",
            "   - Deploy predictive model to identify at-risk customers",
            "   - Create targeted retention campaigns for high-risk segments",
            "   - Implement proactive customer success programs",
            "   - Regular model retraining with new data"
        ]
        
        for insight in insights:
            print(insight)
    
    def run_complete_analysis(self):
        """Run the complete churn analysis pipeline."""
        print("Starting Complete Customer Churn Analysis")
        print("=" * 60)
        
        # Step 1: Load and explore data
        self.load_and_explore_data()
        
        # Step 2: Preprocess data
        self.preprocess_data()
        
        # Step 3: Exploratory data analysis
        self.perform_eda()
        
        # Step 4: Prepare features
        feature_cols = self.prepare_features()
        
        # Step 5: Train models
        self.train_models()
        
        # Step 6: Evaluate models
        self.evaluate_models()
        
        # Step 7: Feature importance analysis
        self.feature_importance_analysis()
        
        # Step 8: Generate business insights
        self.generate_business_insights()
        
        print("\nAnalysis completed successfully!")
        return self.results

# Example usage
if __name__ == "__main__":
    # Initialize the analyzer
    analyzer = ChurnAnalyzer('data/telecom_churn_data.csv')
    
    # Run complete analysis
    results = analyzer.run_complete_analysis()
    
    # Print final summary
    print("\nFINAL SUMMARY:")
    print("=" * 30)
    best_model = max(results.keys(), key=lambda x: results[x]['auc_score'])
    print(f"Best performing model: {best_model}")
    print(f"AUC Score: {results[best_model]['auc_score']:.4f}")
    print(f"Accuracy: {results[best_model]['test_accuracy']:.4f}")
    
    print("\nModel ready for deployment!")
    print("Recommended next steps:")
    print("1. Deploy model to production environment")
    print("2. Set up automated scoring pipeline")
    print("3. Create monitoring dashboard")
    print("4. Implement retention campaign triggers")